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
        if session.hasSession && session.hasCredentials {
            window?.rootViewController = makeRootContainer()
        } else {
            let login = LoginViewController()
            login.onLoginSucceed = { [weak self] in
                self?.routeToRoot()
            }
            window?.rootViewController = login
        }
    }

    private func makeRootContainer() -> RootContainer {
        let session = SessionStore.shared
        let fallback = URL(string: AppConfig.baseURLString) ?? URL(fileURLWithPath: "/")
        let base = NASAddress.httpBaseURL(from: session.nasURL ?? "") ?? fallback
        let api = APIClient(baseURL: base)
        api.token = session.token
        return RootContainer(repository: LibraryRepository(api: api))
    }
}
