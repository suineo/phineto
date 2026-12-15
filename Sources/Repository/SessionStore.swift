import Foundation

/// 登录会话持久化。
///
/// tvOS 上自用侧载场景先用 UserDefaults；后续要抗卸载/更稳妥再迁 Keychain。
/// 这里只存 token / secret / backId，不存密码。
final class SessionStore {

    static let shared = SessionStore()

    private let defaults = UserDefaults.standard

    private enum Key {
        static let token = "phineto.token"
        static let secret = "phineto.secret"
        static let backId = "phineto.backId"
    }

    private init() {}

    private(set) var token: String?
    private(set) var secret: String?
    private(set) var backId: String?

    var hasSession: Bool {
        !(token ?? "").isEmpty
    }

    func save(token: String, secret: String, backId: String) {
        self.token = token
        self.secret = secret
        self.backId = backId
        defaults.set(token, forKey: Key.token)
        defaults.set(secret, forKey: Key.secret)
        defaults.set(backId, forKey: Key.backId)
    }

    /// 启动时从持久化恢复。
    func restore() {
        token = defaults.string(forKey: Key.token)
        secret = defaults.string(forKey: Key.secret)
        backId = defaults.string(forKey: Key.backId)
    }

    func clear() {
        token = nil
        secret = nil
        backId = nil
        defaults.removeObject(forKey: Key.token)
        defaults.removeObject(forKey: Key.secret)
        defaults.removeObject(forKey: Key.backId)
    }
}
