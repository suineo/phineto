import Foundation

/// authx 请求头签名。
///
/// 实测（2026-12-15）算法：
///   signStr = API_KEY + "_" + path + "_" + nonce + "_" + timestamp(ms) + "_" + payloadHash + "_" + API_SECRET
///   sign    = md5(signStr)
///   header  = "nonce=\(nonce)&timestamp=\(timestamp)&sign=\(sign)"
/// GET 的 payloadHash：查询参数按键名排序后拼 `k=v&k=v` 再 md5；无参数 md5("")。
/// POST 的 payloadHash：body 的 md5。签名用未编码原始值，URL 才用编码值。
enum AuthXSigner {

    // MARK: - 凭据

    /// 注意：以下两项来自 Android 版 `FnAuthUtils`。本工程仓库对外公开，
    /// 这里先留占位；真实对接时由使用者在本地填入，不随源码分发。
    /// 【待实现：真实凭据注入】
    private static let apiKey = "<API_KEY>"
    private static let apiSecret = "<API_SECRET>"

    /// 生成 6 位随机数字 nonce。
    private static func makeNonce() -> String {
        let n = 100_000 + Int.random(in: 0...899_999)
        return String(n)
    }

    static func makeHeader(path: String,
                           method: String,
                           query: [String: String] = [:],
                           body: Data? = nil) -> String {
        let nonce = makeNonce()
        let timestamp = String(Int(Date().timeIntervalSince1970 * 1000))

        let payloadHash: String
        if method.uppercased() == "GET" {
            let sorted = query
                .sorted { $0.key < $1.key }
                .map { "\($0.key)=\($0.value)" }
                .joined(separator: "&")
            payloadHash = MD5.hex(sorted)
        } else {
            payloadHash = MD5.hex(body ?? Data())
        }

        let signStr = [apiKey, path, nonce, timestamp, payloadHash, apiSecret]
            .joined(separator: "_")
        let sign = MD5.hex(signStr)

        return "nonce=\(nonce)&timestamp=\(timestamp)&sign=\(sign)"
    }
}
