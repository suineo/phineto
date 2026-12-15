import UIKit

/// 轻量胶囊提示（需求 R6：无需操作的提示走灵动式轻提示，不做模态面板）。
///
/// 单例持有当前 HUD，自动 1.5s 淡出。本批用半透明白底兜底；
/// 后续可换 `UIVisualEffectView` 材质，对外接口不变。
final class ToastHUD {

    static let shared = ToastHUD()

    private var currentHUD: UILabel?
    private var workItem: DispatchWorkItem?

    private init() {}

    static func show(_ message: String) {
        shared.show(message)
    }

    private func show(_ message: String) {
        guard let window = Self.keyWindow() else { return }

        currentHUD?.removeFromSuperview()
        workItem?.cancel()

        let label = UILabel()
        label.text = message
        label.font = .systemFont(ofSize: 24, weight: .medium)
        label.textColor = .label
        label.backgroundColor = UIColor.white.withAlphaComponent(0.16)
        label.layer.cornerRadius = 20
        label.layer.cornerCurve = .continuous
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        label.alpha = 0
        window.addSubview(label)

        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: window.centerXAnchor),
            label.bottomAnchor.constraint(equalTo: window.safeAreaLayoutGuide.bottomAnchor, constant: -60),
            label.leadingAnchor.constraint(greaterThanOrEqualTo: window.leadingAnchor, constant: 80),
            label.trailingAnchor.constraint(lessThanOrEqualTo: window.trailingAnchor, constant: -80),
            label.heightAnchor.constraint(equalToConstant: 56)
        ])
        currentHUD = label

        UIView.animate(withDuration: 0.2) { label.alpha = 1 }

        let work = DispatchWorkItem { [weak self, weak label] in
            guard let label else { return }
            UIView.animate(withDuration: 0.2, animations: { label.alpha = 0 }, completion: { _ in
                label.removeFromSuperview()
                if self?.currentHUD === label { self?.currentHUD = nil }
            })
        }
        workItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)
    }

    private static func keyWindow() -> UIWindow? {
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            if let window = windowScene.windows.first(where: { $0.isKeyWindow }) {
                return window
            }
        }
        return nil
    }
}
