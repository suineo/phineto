import Foundation

/// 把服务端返回的媒体地址统一归一到「当前会话的 NAS 地址」。
///
/// 2026-12-16 新增，动机是「原图要等 5 秒」：
/// fnOS 返回的 `additional.thumbnail.mUrl` / `originalUrl` 既可能是相对路径，
/// 也可能是绝对 URL —— 而绝对 URL 里带的域名是**公网域名**（走中继）。
/// 之前用 `URL(string:relativeTo:)` 直接拼，绝对 URL 会忽略 base，
/// 于是「缩略图走局域网（快）、原图走公网（慢）」这种割裂完全看不出来。
///
/// 本应用只做局域网直连，所以规则很简单：**只取 path + query，主机一律用会话里的**。
enum MediaURLResolver {

    /// - Parameters:
    ///   - raw: 服务端给的地址（相对或绝对都行）
    ///   - base: 会话内规范化后的 NAS 基地址，例如 `http://192.168.31.228:5666`
    static func resolve(_ raw: String?, base: URL) -> URL? {
        guard var text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            return nil
        }
        // 协议相对地址 `//host/path`
        if text.hasPrefix("//") { text = "http:" + text }

        guard let parsed = URL(string: text) else { return nil }

        // 已经是绝对地址：剥掉 scheme/host，只留 path + query。
        if parsed.scheme != nil, parsed.host != nil {
            var comps = URLComponents(url: base, resolvingAgainstBaseURL: false)
            comps?.path = parsed.path
            comps?.query = parsed.query
            return comps?.url
        }

        // 相对路径：以 base 为根拼。
        var comps = URLComponents(url: base, resolvingAgainstBaseURL: false)
        comps?.path = parsed.path.hasPrefix("/") ? parsed.path : "/" + parsed.path
        comps?.query = parsed.query
        return comps?.url
    }
}