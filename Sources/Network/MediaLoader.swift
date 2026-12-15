import UIKit

/// 图片加载：L1 内存位图 → L2 磁盘字节 → 网络，三层。
///
/// 关键约束（前几轮真机已经踩过的）：
///   - 图片流必须带 `accesstoken`，否则整屏 401 占位。
///   - 解码走 ImageIO 降采样，不把整图解进内存（WWDC18《iOS Memory Deep Dive》）。
///   - 内存缓存按位图实际字节计 cost，不按张数拍脑袋。
///
/// 同一 URL+像素档的并发请求合并成一次下载（去重），
/// 避免「预取 + 显示」同时开两条连接各下一遍。
final class MediaLoader {

    static let shared = MediaLoader()

    private let cache = NSCache<NSString, UIImage>()
    private lazy var session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 20
        cfg.timeoutIntervalForResource = 60
        // 图片走我们自己的磁盘层，系统 URLCache 只会白占内存。
        cfg.urlCache = nil
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: cfg,
                          delegate: LocalTrustDelegate(),
                          delegateQueue: nil)
    }()

    /// 位图缓存预算：按屏数估算，一卷 4 列网格可见约 12 张、详情 1 张。
    private static let memoryBudgetBytes = 160 * 1024 * 1024

    /// 在途请求去重表：key → 等待回调列表。只在 `stateQueue` 上访问。
    private let stateQueue = DispatchQueue(label: "phineto.media.state")
    private var inFlight: [String: [(UIImage?) -> Void]] = [:]

    private init() {
        cache.totalCostLimit = Self.memoryBudgetBytes
        cache.countLimit = 400
    }

    // MARK: - 请求

    private func request(for url: URL) -> URLRequest {
        var req = URLRequest(url: url)
        req.cachePolicy = .reloadIgnoringLocalCacheData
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

    /// 加载一张图。命中内存/磁盘都会立刻回调，不阻塞主线程。
    /// - Parameter maxPixelSize: 最长边像素上限；传 0 表示按原始尺寸解码。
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

        // 去重：同一 key 已经在下载，就挂到回调列表上等结果。
        var joined = false
        stateQueue.sync {
            if inFlight[key] != nil {
                inFlight[key]?.append(completion)
                joined = true
            } else {
                inFlight[key] = [completion]
            }
        }
        if joined { return }

        let diskKey = ImageDiskStore.shared.key(url: url, maxPixelSize: maxPixelSize)
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            // L2：磁盘命中直接解码，省掉一次网络往返。
            if let data = ImageDiskStore.shared.data(forKey: diskKey),
               let image = ImageDownsampler.downsample(data: data, maxPixelSize: maxPixelSize) {
                self.cache.setObject(image, forKey: key as NSString, cost: Self.cost(of: image))
                self.finish(key: key, image: image)
                return
            }
            self.fetchRemotely(url: url, key: key, diskKey: diskKey, maxPixelSize: maxPixelSize)
        }
    }

    private func fetchRemotely(url: URL, key: String, diskKey: String, maxPixelSize: CGFloat) {
        let task = session.dataTask(with: request(for: url)) { [weak self] data, _, _ in
            guard let self else { return }
            guard let data, !data.isEmpty else {
                self.finish(key: key, image: nil)
                return
            }
            ImageDiskStore.shared.store(data, forKey: diskKey)
            ImageDiskStore.shared.trimIfNeeded()
            let image = ImageDownsampler.downsample(data: data, maxPixelSize: maxPixelSize)
            if let image {
                self.cache.setObject(image, forKey: key as NSString, cost: Self.cost(of: image))
            }
            self.finish(key: key, image: image)
        }
        task.resume()
    }

    /// 把结果分发给所有等待者，并清掉在途记录。
    private func finish(key: String, image: UIImage?) {
        var waiters: [(UIImage?) -> Void] = []
        stateQueue.sync {
            waiters = inFlight[key] ?? []
            inFlight.removeValue(forKey: key)
        }
        DispatchQueue.main.async {
            waiters.forEach { $0(image) }
        }
    }

    /// 只预热，不回调。列表预取 / 聚焦预取用。
    func preload(url: URL?, maxPixelSize: CGFloat) {
        load(url: url, maxPixelSize: maxPixelSize) { _ in }
    }

    // MARK: - 缓存管理

    /// 同步取内存缓存（cell 复用回显用）。
    func cachedImage(for url: URL?, maxPixelSize: CGFloat = 0) -> UIImage? {
        guard let url else { return nil }
        return cache.object(forKey: Self.cacheKey(url: url, maxPixelSize: maxPixelSize) as NSString)
    }

    /// 内存或磁盘里是否已有这张图（只查文件存在，不读数据，可在主线程调用）。
    func hasCachedData(url: URL?, maxPixelSize: CGFloat) -> Bool {
        guard let url else { return false }
        if cachedImage(for: url, maxPixelSize: maxPixelSize) != nil { return true }
        return ImageDiskStore.shared.hasData(forKey: ImageDiskStore.shared.key(url: url, maxPixelSize: maxPixelSize))
    }

    func handleMemoryWarning() {
        cache.removeAllObjects()
    }

    func clearCache() {
        cache.removeAllObjects()
        ImageDiskStore.shared.clear()
    }
}