import UIKit

/// 登录页：本地连接飞牛 NAS 的地址 / 账号 / 密码。
///
/// 流程：输入 → WSS 握手（`FnOSAuthService`）→ 保存会话 → 进图库。
/// 样式走 tvOS 原生控件，不自绘焦点/遮罩。
final class LoginViewController: UIViewController {

    private let auth: AuthService

    /// 登录成功回调（由 AppDelegate 切到根容器）。
    var onLoginSucceed: (() -> Void)?

    private var addressField: UITextField!
    private var usernameField: UITextField!
    private var passwordField: UITextField!
    private var loginButton: UIButton!
    private var statusLabel: UILabel!
    private var isLoggingIn = false

    init(auth: AuthService = FnOSAuthService()) {
        self.auth = auth
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        buildLayout()
        fillSavedCredentials()
    }

    // MARK: - 布局

    private func buildLayout() {
        let titleLabel = UILabel()
        titleLabel.text = "Phineto"
        titleLabel.font = .systemFont(ofSize: 48, weight: .semibold)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center

        addressField = makeField(placeholder: "NAS 地址，如 192.168.1.100:5667")
        usernameField = makeField(placeholder: "账号")
        passwordField = makeField(placeholder: "密码")
        passwordField.isSecureTextEntry = true

        loginButton = UIButton(type: .system)
        loginButton.setTitle("登录", for: .normal)
        loginButton.titleLabel?.font = .systemFont(ofSize: 28, weight: .medium)
        loginButton.addTarget(self, action: #selector(loginTapped), for: .primaryActionTriggered)

        statusLabel = UILabel()
        statusLabel.font = .systemFont(ofSize: 22)
        statusLabel.textColor = .lightGray
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [
            titleLabel, addressField, usernameField, passwordField, loginButton, statusLabel
        ])
        stack.axis = .vertical
        stack.spacing = 28
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            stack.widthAnchor.constraint(equalToConstant: 640),
            addressField.widthAnchor.constraint(equalTo: stack.widthAnchor),
            usernameField.widthAnchor.constraint(equalTo: stack.widthAnchor),
            passwordField.widthAnchor.constraint(equalTo: stack.widthAnchor),
            loginButton.widthAnchor.constraint(equalToConstant: 240)
        ])

        // 焦点顺序：地址 → 账号 → 密码 → 登录。
        [addressField, usernameField, passwordField, loginButton].forEach {
            $0?.translatesAutoresizingMaskIntoConstraints = false
        }
    }

    private func makeField(placeholder: String) -> UITextField {
        let field = UITextField()
        field.placeholder = placeholder
        field.textColor = .white
        field.font = .systemFont(ofSize: 26)
        field.borderStyle = .roundedRect
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.heightAnchor.constraint(equalToConstant: 64).isActive = true
        return field
    }

    private func fillSavedCredentials() {
        let session = SessionStore.shared
        addressField.text = session.nasURL
        usernameField.text = session.username
        passwordField.text = session.password
    }

    // MARK: - 登录动作

    @objc private func loginTapped() {
        guard !isLoggingIn else { return }

        let address = addressField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let username = usernameField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let password = passwordField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        guard !address.isEmpty, !username.isEmpty, !password.isEmpty else {
            statusLabel.text = "请填写 NAS 地址、账号和密码"
            return
        }

        setLoggingIn(true, status: "正在连接 NAS…")

        auth.login(address: address, username: username, password: password) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                switch result {
                case .success(let session):
                    SessionStore.shared.save(
                        nasURL: address, username: username, password: password,
                        token: session.token, secret: session.secret, backId: session.backId)
                    self.setLoggingIn(false, status: "")
                    self.onLoginSucceed?()
                case .failure(let error):
                    self.setLoggingIn(false, status: "登录失败：\(Self.message(of: error))")
                }
            }
        }
    }

    private func setLoggingIn(_ logging: Bool, status: String) {
        isLoggingIn = logging
        loginButton.isEnabled = !logging
        statusLabel.text = status
    }

    private static func message(of error: Error) -> String {
        guard let authError = error as? AuthError else { return error.localizedDescription }
        switch authError {
        case .invalidAddress:
            return "NAS 地址无效"
        case .missingCredential:
            return "响应缺少 token / secret"
        case .encoding:
            return "报文构造失败"
        case .server(let errno, let result):
            return "服务端错误 \(errno)：\(result)"
        case .transport(let err):
            return err.localizedDescription
        case .crypto(let err):
            return err.localizedDescription
        }
    }
}
