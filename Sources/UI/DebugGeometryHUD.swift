import UIKit

/// 版式几何读数叠加层（仅调试期开启，`AppConfig.Debug.geometryHUD`）。
///
/// 目的：把「左边距 / 右边距」直接算成数字打在画面上。前后三轮靠翻拍照片反推
/// 都被墙面反光与透视干扰（证据等级：实测失败），改成让画面自己报数。
/// 读数里 L / R 是瓦片到屏幕左右物理边缘的 pt 距离，理想值都是 80。
final class DebugGeometryHUD: UIView {

    private let label = UILabel()

    static func attach(to host: UIView) -> DebugGeometryHUD {
        let hud = DebugGeometryHUD(frame: .zero)
        hud.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(hud)
        NSLayoutConstraint.activate([
            hud.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: 16),
            hud.topAnchor.constraint(greaterThanOrEqualTo: host.topAnchor, constant: 16),
            hud.bottomAnchor.constraint(equalTo: host.bottomAnchor, constant: -16)
        ])
        return hud
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = UIColor.black.withAlphaComponent(0.66)
        layer.cornerRadius = 10
        layer.borderWidth = 1
        layer.borderColor = UIColor.systemGreen.withAlphaComponent(0.6).cgColor

        label.numberOfLines = 0
        label.font = .monospacedSystemFont(ofSize: 15, weight: .regular)
        label.textColor = .systemGreen
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            label.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// `gridFrame` 为网格容器在 `host` 中的 frame，`cellFrames` 为可见 cell 在网格里的 frame。
    func refresh(host: UIView, gridFrame: CGRect, collectionFrame: CGRect,
                 offset: CGPoint, contentSize: CGSize, insets: UIEdgeInsets,
                 cellFrames: [CGRect], count: Int) {
        let hostWidth = host.bounds.width
        let lefts = cellFrames.map { gridFrame.minX + $0.minX }
        let rights = cellFrames.map { gridFrame.minX + $0.maxX }
        let l = lefts.min().map { String(format: "%.1f", $0) } ?? "-"
        let r = rights.max().map { String(format: "%.1f", hostWidth - $0) } ?? "-"
        let colWidth = cellFrames.first.map { String(format: "%.1f", $0.width) } ?? "-"

        label.text = """
        screen \(Int(hostWidth))x\(Int(host.bounds.height))  safe L\(Int(host.safeAreaInsets.left)) R\(Int(host.safeAreaInsets.right))
        grid   x=\(String(format: "%.1f", gridFrame.minX)) w=\(String(format: "%.1f", gridFrame.width))
        cv     x=\(String(format: "%.1f", collectionFrame.minX)) w=\(String(format: "%.1f", collectionFrame.width))
        off    (\(String(format: "%.1f", offset.x)), \(String(format: "%.1f", offset.y)))
        size   \(String(format: "%.0f", contentSize.width))x\(String(format: "%.0f", contentSize.height))
        inset  L\(Int(insets.left)) R\(Int(insets.right))
        cell   w=\(colWidth)  n=\(cellFrames.count)/\(count)
        LEFT \(l)   RIGHT \(r)   (目标 80 / 80)
        """
    }
}