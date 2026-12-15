import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {

        SessionStore.shared.restore()

        guard let baseURL = URL(string: AppConfig.baseURLString) else {
            fatalError("无效的 baseURL：\(AppConfig.baseURLString)")
        }
        let api = APIClient(baseURL: baseURL)
        let repository = LibraryRepository(api: api)

        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = RootContainer(repository: repository)
        window.makeKeyAndVisible()
        self.window = window

        return true
    }
}
