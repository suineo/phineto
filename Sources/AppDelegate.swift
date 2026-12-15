import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {

        SessionStore.shared.restore()

        let window = UIWindow(frame: UIScreen.main.bounds)
        self.window = window
        routeToRoot()
        window.makeKeyAndVisible()

        return true
    }

    /// 内存压力：清掉位图缓存，磁盘/网络可重建（需求文档 §4.5.6）。
    func applicationDidReceiveMemoryWarning(_ application: UIApplication) {
        MediaLoader.shared.handleMemoryWarning()
    }

    // MARK: - 路由

    private func routeToRoot() {
        let session = SessionStore.shared
        if session.hasSession && session.hasCredentials, let root = makeRootContainer() {
            window?.rootViewController = root
        } else {
            let login = LoginViewController()
            login.onLoginSucceed = { [weak self] in
                self?.routeToRoot()
            }
            window?.rootViewController = login
        }
    }

    /// 只用会话里保存的局域网地址。
    /// **不再回落到公网域名**：真机出现过「用户填了 192.168.x.x:5666，但解析失败后
    /// 静默用 suineo.fnos.net，一张 247KB 的图走了 37 秒」——这类问题不能静默发生。
    private func makeRootContainer() -> RootContainer? {
        let session = SessionStore.shared
        guard let raw = session.nasURL,
              let base = NASAddress.baseURL(from: raw) else { return nil }
        let api = APIClient(baseURL: base)
        api.token = session.token
        return RootContainer(repository: LibraryRepository(api: api))
    }
}
