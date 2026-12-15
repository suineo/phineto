import UIKit

/// 图片加载 + 内存缓存。
///
/// 定位：L1 解码位图缓存（对应 Android 的 Glide 资源缓存）。磁盘层（L2）按
/// 需求文档 §4.5 后续接入，这里先把「降采样 + 按字节计成本 + 内存压力响应」做对。
///
/// 关键约束：
///   - 图片流必须带 `accesstoken`，否则整屏 401 占位（2026-12-15 真机实测）。
///   - 解码走 ImageIO 降采样，不把整图解码进内存（WWDC18 依据）。
///   - 缓存按位图实际字节计 cost，不按张数拍脑袋；内存紧张时系统可自动逐出。
final class MediaLoader {

    static let shared = MediaLoader()

    private let cache = NSCache<NSString, UIImage>()
    private lazy var session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 15
        // delegateQueue 用系统队列：下载与解码都不在主线程。
        return URLSession(configuration: cfg,
                          delegate: LocalTrustDelegate(),
                          delegateQueue: nil)
    }()

    /// 位图缓存预算。Apple TV 机型内存不同，这里取保守值，
    /// 真实上限按需求文档 §4.5 用 Instruments 实测后再调【待测】。
    private static let memoryBudgetBytes = 160 * 1024 * 1024

    private init() {
        cache.totalCostLimit = Self.memoryBudgetBytes
        cache.countLimit = 400
    }

    // MARK: - 请求

    private func request(for url: URL) -> URLRequest {
        var req = URLRequest(url: url)
        if let token = SessionStore.shared.token, !token.isEmpty {
            req.setValue(token, forHTTPHeaderField: "accesstoken")
        }
        return req
    }

    private static func cacheKey(url: URL, maxPixelSize: CGFloat) -> String {
        maxPixelSize > 0 ? "\(url.absoluteString)#\(Int(maxPixelSize))" : url.absoluteString
    }

    private static func cost(of image: UIImage) -> Int {
        guard let cg = image.cgImage else { return 0 }
        return cg.bytesPerRow * cg.height
    }

    // MARK: - 加载

    /// 加载一张图。
    /// - Parameter maxPixelSize: 最长边像素上限；传 0 表示按原始尺寸解码（详情大图用）。
    func load(url: URL?,
              maxPixelSize: CGFloat = 0,
              completion: @escaping (UIImage?) -> Void) {
        guard let url else {
            completion(nil)
            return
        }

        let key = Self.cacheKey(url: url, maxPixelSize: maxPixelSize)
        if let hit = cache.object(forKey: key as NSString) {
            DispatchQueue.main.async { completion(hit) }
            return
        }

        let task = session.dataTask(with: request(for: url)) { [weak self] data, _, _ in
            guard let self else { return }
            guard let data, !data.isEmpty else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            let image = ImageDownsampler.downsample(data: data, maxPixelSize: maxPixelSize)
            if let image {
                self.cache.setObject(image,
                                     forKey: key as NSString,
                                     cost: Self.cost(of: image))
            }
            DispatchQueue.main.async { completion(image) }
        }
        task.resume()
    }

    /// 只预热进缓存，不回调。列表预取用（§4.5 预取项）。
    func preload(url: URL?, maxPixelSize: CGFloat) {
        load(url: url, maxPixelSize: maxPixelSize) { _ in }
    }

    // MARK: - 缓存管理

    /// 同步取缓存（cell 复用回显，取不到返回 nil）。
    func cachedImage(for url: URL?, maxPixelSize: CGFloat = 0) -> UIImage? {
        guard let url else { return nil }
        let key = Self.cacheKey(url: url, maxPixelSize: maxPixelSize)
        return cache.object(forKey: key as NSString)
    }

    /// 内存紧张时清掉位图缓存，需要时从网络/磁盘重建。
    func handleMemoryWarning() {
        cache.removeAllObjects()
    }

    func clearCache() {
        cache.removeAllObjects()
    }
}