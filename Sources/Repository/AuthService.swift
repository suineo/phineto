import Foundation

/// 登录成功后的会话凭据。
struct AuthSession {
    let token: String
    let secret: String
    let backId: String
}

/// 鉴权服务协议。UI / Repository 只依赖这个协议，不绑死具体握手实现。
protocol AuthService {
    func login(username: String,
               password: String,
               completion: @escaping (Result<AuthSession, Error>) -> Void)
}

/// 占位鉴权：先返回假会话，让 UI 骨架与导航链路能跑通。
///
/// 【待实现：FnOSAuthService】
/// 真实 NAS 握手链路（2026-12-15 实测）：
///   1. WSS `wss://<host>/websocket?type=main`
///   2. 发 `util.crypto.getRSAPub`，收 `{pub, si}`
///   3. 登录体 `{reqid,user,password,deviceType:"AndroidTV",deviceName:"Android-TV-Box",stay:false,req:"user.login",si}`
///   4. AES-256-CBC/PKCS5（key 32 字符、iv 16 字节）加密登录体
///   5. RSA/ECB/PKCS1Padding 加密 AES key
///   6. 外层 `{"req":"encrypted","iv","rsa","aes"}` 发出
///   7. 收 `result=succ` + token + secret + backId
/// reqid 格式：`%08x`(秒) + 16 个 0 + `%04x`(自增)。
final class MockAuthService: AuthService {

    func login(username: String,
               password: String,
               completion: @escaping (Result<AuthSession, Error>) -> Void) {
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.4) {
            completion(.success(AuthSession(token: "mock-token",
                                           secret: "mock-secret",
                                           backId: "mock-back")))
        }
    }
}
