import UIKit

/// 图片加载 + 内存缓存。
///
/// 本批只做内存缓存（`NSCache`，上限 128 张）；磁盘缓存、按屏预取、ICC 后补
/// 放到后续批次。完成回调一律回主线程。
final class MediaLoader {

    static let shared = MediaLoader()

    private let cache = NSCache<NSString, UIImage>()
    private lazy var session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 15
        // delegateQueue 用系统队列：解码与回调不在主线程，避免大图解码卡 UI。
        return URLSession(configuration: cfg,
                          delegate: LocalTrustDelegate(),
                          delegateQueue: nil)
    }()

    private init() {
        cache.countLimit = 128
    }

    /// 图片流必须带 `accesstoken`（实测：不带会 401，表现为整屏纯色占位）。
    private func request(for url: URL) -> URLRequest {
        var req = URLRequest(url: url)
        if let token = SessionStore.shared.token, !token.isEmpty {
            req.setValue(token, forHTTPHeaderField: "accesstoken")
        }
        return req
    }

    /// 加载一张图。url 为 nil 或失败时回调 nil，由 cell 画占位。
    func load(url: URL?, completion: @escaping (UIImage?) -> Void) {
        guard let url else {
            completion(nil)
            return
        }

        if let hit = cache.object(forKey: url.absoluteString as NSString) {
            DispatchQueue.main.async { completion(hit) }
            return
        }

        let task = session.dataTask(with: request(for: url)) { [weak self] data, _, _ in
            guard let self else { return }
            let image = data.flatMap { UIImage(data: $0) }
            if let image {
                self.cache.setObject(image, forKey: url.absoluteString as NSString)
            }
            DispatchQueue.main.async { completion(image) }
        }
        task.resume()
    }

    /// 同步取缓存（用于cell复用回显，取不到返回 nil）。
    func cachedImage(for url: URL?) -> UIImage? {
        guard let url else { return nil }
        return cache.object(forKey: url.absoluteString as NSString)
    }

    func clearCache() {
        cache.removeAllObjects()
    }
}
