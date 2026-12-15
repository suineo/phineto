import Foundation

/// 图片磁盘缓存（L2）。
///
/// 为什么必须自己做，不能用 `URLCache`：
///   - 图片流请求带 `accesstoken` 头，且服务端不返回可用于协商缓存的响应头，
///     `URLCache` 基本不会命中；
///   - 我们需要按「URL + 目标像素档」分键，因为同一张图在瓦片和详情是两份数据。
///
/// 只存下载回来的原始字节（JPEG/HEIC），不存解码后的位图：
/// 位图占 4 倍以上体积且无法跨进程复用，解码到 1920 只要几十毫秒。
///
/// 对应 Android 侧 Glide 的 DATA_CACHE（512MB 磁盘），这里取 320MB，LRU 按修改时间淘汰。
final class ImageDiskStore {

    static let shared = ImageDiskStore()

    private let root: URL
    private let queue = DispatchQueue(label: "phineto.image.disk", qos: .utility)
    private let limitBytes: Int64 = 320 * 1024 * 1024

    private init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        root = base.appendingPathComponent("media", isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    func key(url: URL, maxPixelSize: CGFloat) -> String {
        MD5.hex("\(url.absoluteString)|\(Int(maxPixelSize))")
    }

    /// 只判断存在，不读内容（主线程安全，用于"还需不需要等网络"的决策）。
    func hasData(forKey key: String) -> Bool {
        FileManager.default.fileExists(atPath: root.appendingPathComponent(key).path)
    }

    /// 同步读（调用方保证在后台队列）。命中返回字节，未命中 nil。
    func data(forKey key: String) -> Data? {
        let file = root.appendingPathComponent(key)
        guard let data = try? Data(contentsOf: file, options: .mappedIfSafe) else { return nil }
        // 触碰一次修改时间，供 LRU 淘汰排序。
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: file.path)
        return data
    }

    /// 异步写。写失败只是没有缓存，不影响本次显示。
    func store(_ data: Data, forKey key: String) {
        queue.async { [weak self] in
            guard let self else { return }
            let file = self.root.appendingPathComponent(key)
            try? data.write(to: file, options: .atomic)
        }
    }

    /// 超过预算时按最久未使用删除，直到降到 80%。
    func trimIfNeeded() {
        queue.async { [weak self] in
            guard let self else { return }
            let fm = FileManager.default
            guard let files = try? fm.contentsOfDirectory(
                at: self.root,
                includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
                options: .skipsHiddenFiles) else { return }

            var entries: [(URL, Int64, Date)] = []
            var total: Int64 = 0
            for file in files {
                let values = try? file.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
                let size = Int64(values?.fileSize ?? 0)
                total += size
                entries.append((file, size, values?.contentModificationDate ?? .distantPast))
            }
            guard total > self.limitBytes else { return }

            let target = Int64(Double(self.limitBytes) * 0.8)
            for (file, size, _) in entries.sorted(by: { $0.2 < $1.2 }) {
                guard total > target else { break }
                try? fm.removeItem(at: file)
                total -= size
            }
        }
    }

    func clear() {
        queue.async { [weak self] in
            guard let self else { return }
            try? FileManager.default.removeItem(at: self.root)
            try? FileManager.default.createDirectory(at: self.root, withIntermediateDirectories: true)
        }
    }
}