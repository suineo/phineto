import Foundation

/// 登录会话持久化。
///
/// tvOS 上自用侧载场景先用 UserDefaults；后续要抗卸载/更稳妥再迁 Keychain。
/// 存：NAS 地址、账号、密码、token / secret / backId。
/// 【待实现：密码迁 Keychain，本批先 UserDefaults 明文，仅限本地自用】
final class SessionStore {

    static let shared = SessionStore()

    private let defaults = UserDefaults.standard

    private enum Key {
        static let nasURL = "phineto.nasURL"
        static let username = "phineto.username"
        static let password = "phineto.password"
        static let token = "phineto.token"
        static let secret = "phineto.secret"
        static let backId = "phineto.backId"
    }

    private init() {}

    private(set) var nasURL: String?
    private(set) var username: String?
    private(set) var password: String?
    private(set) var token: String?
    private(set) var secret: String?
    private(set) var backId: String?

    /// 已保存可复用的凭据（地址 + 账号 + 密码齐全）。
    var hasCredentials: Bool {
        !(nasURL ?? "").isEmpty && !(username ?? "").isEmpty && !(password ?? "").isEmpty
    }

    var hasSession: Bool {
        !(token ?? "").isEmpty
    }

    /// 保存登录凭据与会话。
    func save(nasURL: String, username: String, password: String,
              token: String, secret: String, backId: String) {
        self.nasURL = nasURL
        self.username = username
        self.password = password
        self.token = token
        self.secret = secret
        self.backId = backId
        defaults.set(nasURL, forKey: Key.nasURL)
        defaults.set(username, forKey: Key.username)
        defaults.set(password, forKey: Key.password)
        defaults.set(token, forKey: Key.token)
        defaults.set(secret, forKey: Key.secret)
        defaults.set(backId, forKey: Key.backId)
    }

    /// 启动时从持久化恢复。
    func restore() {
        nasURL = defaults.string(forKey: Key.nasURL)
        username = defaults.string(forKey: Key.username)
        password = defaults.string(forKey: Key.password)
        token = defaults.string(forKey: Key.token)
        secret = defaults.string(forKey: Key.secret)
        backId = defaults.string(forKey: Key.backId)
    }

    func clear() {
        nasURL = nil
        username = nil
        password = nil
        token = nil
        secret = nil
        backId = nil
        [Key.nasURL, Key.username, Key.password, Key.token, Key.secret, Key.backId]
            .forEach { defaults.removeObject(forKey: $0) }
    }
}
