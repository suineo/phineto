import Foundation

/// 登录成功后的会话凭据。
struct AuthSession {
    let token: String
    let secret: String
    let backId: String
}

/// 鉴权服务协议。UI / Repository 只依赖这个协议，不绑死具体握手实现。
protocol AuthService {
    func login(address: String,
               username: String,
               password: String,
               completion: @escaping (Result<AuthSession, Error>) -> Void)
}

/// 鉴权错误分类。
enum AuthError: Error {
    case invalidAddress
    case missingCredential
    case encoding
    case server(errno: Int, result: String)
    case transport(Error)
    case crypto(Error)
}

/// 真实 fnOS NAS 握手。
///
/// 链路（2026-12-15 实测，对齐 Android `FnWebSocketClient` / `FnProtocolUtils`）：
///   1. WSS `wss://<host>/websocket?type=main`
///   2. 发 `util.crypto.getRSAPub`，收 `{pub, si}`
///   3. 登录体 `{reqid,user,password,deviceType:"AndroidTV",deviceName:"Android-TV-Box",stay:false,req:"user.login",si}`
///   4. AES-256-CBC/PKCS5（key 32 字符、iv 16 字节）加密登录体
///   5. RSA/ECB/PKCS1Padding 加密 AES key（iv 明文放外层）
///   6. 外层 `{"req":"encrypted","iv","rsa","aes"}` 发出
///   7. 收 `result=succ` + token + secret + backId
/// reqid 格式：`%08x`(秒) + 16 个 0 + `%04x`(自增)。
final class FnOSAuthService: AuthService {

    private var ws: FnWebSocketClient?
    private var reqidIndex = 1
    private var username = ""
    private var password = ""
    private var continuation: ((Result<AuthSession, Error>) -> Void)?

    func login(address: String,
               username: String,
               password: String,
               completion: @escaping (Result<AuthSession, Error>) -> Void) {
        continuation = completion
        self.username = username
        self.password = password

        guard let httpURL = NASAddress.normalize(address),
              let wsURL = NASAddress.wsURL(from: httpURL) else {
            completion(.failure(AuthError.invalidAddress))
            return
        }

        let ws = FnWebSocketClient()
        self.ws = ws
        ws.connect(url: wsURL, delegate: self)
    }

    // MARK: - 报文构造

    private func nextReqid() -> String {
        let seconds = Int(Date().timeIntervalSince1970)
        let t = String(format: "%08x", seconds)
        let e = String(format: "%04x", reqidIndex)
        reqidIndex += 1
        return t + "0000000000000000" + e
    }

    private func performEncryptedLogin(_ ws: FnWebSocketClient, pub: String, si: String) {
        let raw: [String: Any] = [
            "reqid": nextReqid(),
            "user": self.username,
            "password": self.password,
            "deviceType": "AndroidTV",
            "deviceName": "Android-TV-Box",
            "stay": false,
            "req": "user.login",
            "si": si
        ]

        guard let rawData = try? JSONSerialization.data(withJSONObject: raw),
              let rawString = String(data: rawData, encoding: .utf8) else {
            finish(.failure(AuthError.encoding))
            return
        }

        let aesKey = CryptoUtils.randomString(length: 32)
        let iv = CryptoUtils.randomIV()

        do {
            let aesCipher = try CryptoUtils.aesEncrypt(
                Data(rawString.utf8), key: Data(aesKey.utf8), iv: iv)

            guard let der = CryptoUtils.publicKeyDER(fromPEM: pub) else {
                let err = NSError(domain: "Phineto", code: -1,
                                  userInfo: [NSLocalizedDescriptionKey: "公钥格式无效"])
                finish(.failure(AuthError.crypto(err)))
                return
            }
            let rsaCipher = try CryptoUtils.rsaEncrypt(Data(aesKey.utf8), publicKeyDER: der)

            let payload: [String: Any] = [
                "req": "encrypted",
                "iv": iv.base64EncodedString(),
                "rsa": rsaCipher.base64EncodedString(),
                "aes": aesCipher.base64EncodedString()
            ]
            ws.send(json: payload)
        } catch {
            finish(.failure(AuthError.crypto(error)))
        }
    }

    private func finish(_ result: Result<AuthSession, Error>) {
        continuation?(result)
        continuation = nil
    }
}

// MARK: - FnWebSocketClientDelegate

extension FnOSAuthService: FnWebSocketClientDelegate {

    func wsDidOpen(_ client: FnWebSocketClient) {
        client.startKeepalive()
        client.send(json: ["req": "util.crypto.getRSAPub", "reqid": nextReqid()])
    }

    func ws(_ client: FnWebSocketClient, didReceiveJSON json: [String: Any]) {
        if json["res"] as? String == "pong" { return }

        // 1. 收到 RSA 公钥与 si，发起加密登录。
        if let pub = json["pub"] as? String {
            let si = json["si"] as? String ?? ""
            performEncryptedLogin(client, pub: pub, si: si)
            return
        }

        // 2. 登录成功。
        if json["result"] as? String == "succ" {
            guard let token = json["token"] as? String,
                  let secret = json["secret"] as? String else {
                finish(.failure(AuthError.missingCredential))
                return
            }
            let backId = json["backId"] as? String ?? ""
            client.close()
            finish(.success(AuthSession(token: token, secret: secret, backId: backId)))
            return
        }

        // 3. 服务端错误。
        if let errno = json["errno"] as? Int {
            let result = json["result"] as? String ?? ""
            client.close()
            finish(.failure(AuthError.server(errno: errno, result: result)))
        }
    }

    func ws(_ client: FnWebSocketClient, didFail error: Error) {
        client.close()
        finish(.failure(AuthError.transport(error)))
    }
}
