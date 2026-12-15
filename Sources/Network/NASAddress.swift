import Foundation

/// NAS 地址规范化与派生，对齐 Android 版 `UrlUtils`。
///
/// 端口约定（实测）：5666 走 HTTP，5667 走 HTTPS。
/// 输入规则：
///   - 显式 `http://` / `https://` —— 只认用户写的；
///   - 写了端口 —— 按端口定协议（5667 HTTPS，其余 HTTP）；
///   - 裸 host —— 补默认端口（本批默认走 https:5667；http:5666 回退列 TODO）。
enum NASAddress {

    static let portHTTP = "5666"
    static let portHTTPS = "5667"

    /// 规范化输入，返回完整 `http(s)://host:port`；无法解析返回 nil。
    static func normalize(_ input: String) -> String? {
        var rest = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rest.isEmpty else { return nil }

        var scheme: String?
        if rest.hasPrefix("https://") {
            scheme = "https://"
            rest = String(rest.dropFirst(8))
        } else if rest.hasPrefix("http://") {
            scheme = "http://"
            rest = String(rest.dropFirst(7))
        }

        if let slash = rest.firstIndex(of: "/") { rest = String(rest[..<slash]) }

        var port: String?
        // 简化：普通 IPv4 / 域名取最后一个冒号后的端口；IPv6 字面量（[::1]）处理列 TODO。
        if let colon = rest.lastIndex(of: ":"), !rest.hasPrefix("[") {
            port = String(rest[rest.index(after: colon)...])
        }

        if scheme == nil {
            scheme = port == portHTTPS ? "https://" : "http://"
        }
        if port == nil || port!.isEmpty {
            let fallback = scheme == "https://" ? portHTTPS : portHTTP
            return scheme! + rest + ":" + fallback
        }
        return scheme! + rest
    }

    /// `http(s)://host:port` → `ws(s)://host:port/websocket?type=main`。
    static func wsURL(from httpURL: String) -> URL? {
        let ws: String
        if httpURL.hasPrefix("https://") {
            ws = "wss://" + String(httpURL.dropFirst(8))
        } else if httpURL.hasPrefix("http://") {
            ws = "ws://" + String(httpURL.dropFirst(7))
        } else {
            ws = "ws://" + httpURL
        }
        return URL(string: ws + "/websocket?type=main")
    }

    /// `http(s)://host:port` 派生 HTTP API base URL。
    /// - 注意：必须先 `normalize` 再 `URL(string:)`。
    ///   直接 `URL(string: "192.168.31.228:5666")` 会解析失败（Scheme 不能以数字开头），
    ///   返回 nil 后被上层静默兜底成公网域名 —— 真机上表现为「图片走了公网、37 秒才出」。
    static func baseURL(from raw: String) -> URL? {
        guard let normalized = normalize(raw) else { return nil }
        return URL(string: normalized)
    }

    /// 兼容旧调用（内部同样走 normalize）。
    static func httpBaseURL(from httpURL: String) -> URL? {
        baseURL(from: httpURL)
    }
}
