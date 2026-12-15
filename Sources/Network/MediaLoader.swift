import UIKit

/// 一次图片请求的实测数据，供 NetworkHUD 显示。
/// 有它就能分清「服务端出图慢」「文件太大」「解码慢」三件事，不靠猜。
struct ImageFetchMetrics {
    /// 完整来源：`http://192.168.31.228:5666`。只打 host 会看不出协议和端口，
    /// 上一版就是因为这个把「走了公网」看漏了。
    let origin: String
    let path: String
    let statusCode: Int
    let byteCount: Int
    let transferMs: Int
    let decodeMs: Int
    let hitDisk: Bool

    var summary: String {
        let mb = Double(byteCount) / (1024 * 1024)
        let size = mb >= 1 ? String(format: "%.1fMB", mb) : "\(byteCount / 1024)KB"
        let src = hitDisk ? "磁盘命中" : "网络"
        return "\(origin) · \(statusCode) · \(size) · \(src) \(transferMs)ms · 解码 \(decodeMs)ms"
    }
}

/// 图片加载：L1 内存位图 → L2 磁盘字节 → 网络，三层。
///
/// 关键约束（前几轮真机已经踩过的）：
///   - 图片流必须带 `accesstoken`，否则整屏 401 占位。
///   - 解码走 ImageIO 降采样，不把整图解进内存（WWDC18《iOS Memory Deep Dive》）。
///   - 内存缓存按位图实际字节计 cost，不按张数拍脑袋。
///
/// 同一 URL 的并发请求合并成一次下载（去重）。
///
/// 2026-12-16 三条提速改动（对应「原图要等 5 秒」）：
///   1. **两条独立 URLSession**：瓦片用 `gridSession`（6 连接），详情用 `detailSession`
///      （4 连接 + `.responsiveData` 网络服务类型）。否则首屏几十个缩略图把 HTTP/1.1
///      的 6 条连接占满，点进大图后 o 档请求排在队尾，等多久取决于队列长度。
///   2. **L2 按 URL 单键**：同一份字节不再因解码尺寸不同下载两遍。
///   3. **聚焦预取只下字节不解码**（`prefetchBytes`）：o 档动辄十几 MB，
///      在列表里逐张解码 3840 只会拖慢整个网格；进详情页时再从磁盘读、解一次。
final class MediaLoader {

    static let shared = MediaLoader()

    /// 请求优先级：决定走哪条 session。
    enum Priority {
        case grid
        case detail
    }

    /// 最近一次详情请求的实测数据（只保留一条，够诊断用）。
    var onMetrics: ((ImageFetchMetrics) -> Void)?

    private let cache = NSCache<NSString, UIImage>()

    private lazy var gridSession: URLSession = Self.makeSession(maxConnections: 6,
                                                               serviceType: .default)

    /// 详情专用 session：独立连接池，永远不排在瓦片后面。
    private lazy var detailSession: URLSession = Self.makeSession(maxConnections: 4,
                                                                 serviceType: .responsiveData)

    private static func makeSession(maxConnections: Int,
                                    serviceType: URLRequest.NetworkServiceType) -> URLSession {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 20
        cfg.timeoutIntervalForResource = 120
        // 图片走我们自己的磁盘层，系统 URLCache 只会白占内存。
        cfg.urlCache = nil
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.httpMaximumConnectionsPerHost = maxConnections
        cfg.networkServiceType = serviceType
        return URLSession(configuration: cfg,
                          delegate: LocalTrustDelegate(),
                          delegateQueue: nil)
    }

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

    private func request(for url: URL, priority: Priority) -> URLRequest {
        var req = URLRequest(url: url)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.networkServiceType = priority == .detail ? .responsiveData : .default
        if let token = SessionStore.shared.token, !token.isEmpty {
            req.setValue(token, forHTTPHeaderField: "accesstoken")
        }
        return req
    }

    private static func cacheKey(url: URL,
                                 maxPixelSize: CGFloat,
                                 aspect: CGFloat = 0,
                                 cornerRadius: CGFloat = 0) -> String {
        "\(url.absoluteString)#\(Int(maxPixelSize))#\(Int(aspect * 100))#\(Int(cornerRadius))"
    }

    private static func cost(of image: UIImage) -> Int {
        guard let cg = image.cgImage else { return 0 }
        return cg.bytesPerRow * cg.height
    }

    // MARK: - 加载

    /// 加载一张图。命中内存/磁盘都会立刻回调，不阻塞主线程。
    /// - Parameters:
    ///   - maxPixelSize: 最长边像素上限；传 0 表示按原始尺寸解码。
    ///   - aspect: 目标宽高比（宽/高），>0 时解码阶段就中心裁好，
    ///     避免 `scaleAspectFill` 把烘焙好的圆角裁掉。
    ///   - cornerRadius: 圆角半径（像素），>0 时烘焙进 alpha（见 ImageDownsampler）。
    func load(url: URL?,
              maxPixelSize: CGFloat = 0,
              aspect: CGFloat = 0,
              cornerRadius: CGFloat = 0,
              priority: Priority = .grid,
              completion: @escaping (UIImage?) -> Void) {
        guard let url else {
            completion(nil)
            return
        }

        let key = Self.cacheKey(url: url, maxPixelSize: maxPixelSize,
                                aspect: aspect, cornerRadius: cornerRadius)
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

        let diskKey = ImageDiskStore.shared.key(url: url)
        DispatchQueue.global(qos: priority == .detail ? .userInitiated : .utility).async { [weak self] in
            guard let self else { return }
            // L2：磁盘命中直接解码，省掉一次网络往返。
            if let data = ImageDiskStore.shared.data(forKey: diskKey) {
                let decodeStart = CFAbsoluteTimeGetCurrent()
                if let image = ImageDownsampler.downsample(data: data,
                                                          maxPixelSize: maxPixelSize,
                                                          aspect: aspect,
                                                          cornerRadius: cornerRadius) {
                    let decodeMs = Int((CFAbsoluteTimeGetCurrent() - decodeStart) * 1000)
                    self.cache.setObject(image, forKey: key as NSString, cost: Self.cost(of: image))
                    self.report(url: url, status: 200, bytes: data.count,
                                transferMs: 0, decodeMs: decodeMs, hitDisk: true)
                    self.finish(key: key, image: image)
                    return
                }
            }
            self.fetchRemotely(url: url, key: key, diskKey: diskKey,
                               maxPixelSize: maxPixelSize, aspect: aspect,
                               cornerRadius: cornerRadius,
                               priority: priority)
        }
    }

    private func fetchRemotely(url: URL,
                               key: String,
                               diskKey: String,
                               maxPixelSize: CGFloat,
                               aspect: CGFloat,
                               cornerRadius: CGFloat,
                               priority: Priority) {
        let start = CFAbsoluteTimeGetCurrent()
        let session = priority == .detail ? detailSession : gridSession
        let task = session.dataTask(with: request(for: url, priority: priority)) { [weak self] data, response, _ in
            guard let self else { return }
            let transferMs = Int((CFAbsoluteTimeGetCurrent() - start) * 1000)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard let data, !data.isEmpty else {
                self.finish(key: key, image: nil)
                return
            }

            ImageDiskStore.shared.store(data, forKey: diskKey)
            ImageDiskStore.shared.trimIfNeeded()

            let decodeStart = CFAbsoluteTimeGetCurrent()
            let image = ImageDownsampler.downsample(data: data,
                                                    maxPixelSize: maxPixelSize,
                                                    aspect: aspect,
                                                    cornerRadius: cornerRadius)
            let decodeMs = Int((CFAbsoluteTimeGetCurrent() - decodeStart) * 1000)
            if let image {
                self.cache.setObject(image, forKey: key as NSString, cost: Self.cost(of: image))
            }
            self.report(url: url, status: status, bytes: data.count,
                        transferMs: transferMs, decodeMs: decodeMs, hitDisk: false)
            self.finish(key: key, image: image)
        }
        task.resume()
    }

    private func report(url: URL, status: Int, bytes: Int,
                        transferMs: Int, decodeMs: Int, hitDisk: Bool) {
        var origin = (url.scheme ?? "") + "://" + (url.host ?? "-")
        if let port = url.port { origin += ":\(port)" }
        let metrics = ImageFetchMetrics(origin: origin,
                                        path: url.lastPathComponent,
                                        statusCode: status,
                                        byteCount: bytes,
                                        transferMs: transferMs,
                                        decodeMs: decodeMs,
                                        hitDisk: hitDisk)
        DispatchQueue.main.async { [weak self] in self?.onMetrics?(metrics) }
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
            // 烘焙过圆角的位图用不上第二次（同 URL 只会按同一半径取），
            // 不占 L1 预算，这里不再额外处理。
        }
    }

    /// 只预热，不回调。列表预取用（瓦片尺寸，需要位图）。
    func preload(url: URL?, maxPixelSize: CGFloat, aspect: CGFloat = 0, cornerRadius: CGFloat = 0) {
        load(url: url, maxPixelSize: maxPixelSize, aspect: aspect,
             cornerRadius: cornerRadius) { _ in }
    }

    /// 只把字节拉进磁盘，不解码。
    /// 聚焦预取 o 档时用：十几 MB 的原图不该在列表里解码 3840px，
    /// 也不能让它在详情页才开始下载。
    func prefetchBytes(url: URL?, priority: Priority = .grid) {
        guard let url else { return }
        let diskKey = ImageDiskStore.shared.key(url: url)
        if ImageDiskStore.shared.hasData(forKey: diskKey) { return }

        let key = "bytes:\(diskKey)"
        var joined = false
        stateQueue.sync {
            if inFlight[key] != nil {
                joined = true
            } else {
                inFlight[key] = []
            }
        }
        if joined { return }

        let session = priority == .detail ? detailSession : gridSession
        let task = session.dataTask(with: request(for: url, priority: priority)) { [weak self] data, _, _ in
            guard let self else { return }
            if let data, !data.isEmpty {
                ImageDiskStore.shared.store(data, forKey: diskKey)
                ImageDiskStore.shared.trimIfNeeded()
            }
            self.stateQueue.sync { self.inFlight.removeValue(forKey: key) }
        }
        task.resume()
    }

    // MARK: - 缓存管理

    /// 同步取内存缓存（cell 复用回显用）。
    func cachedImage(for url: URL?,
                     maxPixelSize: CGFloat = 0,
                     aspect: CGFloat = 0,
                     cornerRadius: CGFloat = 0) -> UIImage? {
        guard let url else { return nil }
        let key = Self.cacheKey(url: url, maxPixelSize: maxPixelSize,
                                aspect: aspect, cornerRadius: cornerRadius)
        return cache.object(forKey: key as NSString)
    }

    /// 内存或磁盘里是否已有这张图（只查文件存在，不读数据，可在主线程调用）。
    func hasCachedData(url: URL?) -> Bool {
        guard let url else { return false }
        if cachedImage(for: url, maxPixelSize: ScreenMetrics.tileMaxPixel) != nil { return true }
        return ImageDiskStore.shared.hasData(forKey: ImageDiskStore.shared.key(url: url))
    }

    func handleMemoryWarning() {
        cache.removeAllObjects()
    }

    func clearCache() {
        cache.removeAllObjects()
        ImageDiskStore.shared.clear()
    }
}