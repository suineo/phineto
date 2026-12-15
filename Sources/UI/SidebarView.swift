import UIKit

/// 侧栏选中回调。
protocol SidebarViewDelegate: AnyObject {
    func sidebar(_ sidebar: SidebarView, didSelect entry: SidebarEntry)
}

/// 自绘侧栏。
///
/// 形态对齐 tvOS 26 Apple TV app：默认隐藏，唤出后竖排条目，选中条目高亮。
/// 公开 API 没有现成 sidebar 组件（`UITabBarController` 在 Apple TV 只给常规 tab bar），
/// 所以材质用系统 `UIVisualEffectView`，焦点交给系统，只自绘行布局。
final class SidebarView: UIView {

    weak var delegate: SidebarViewDelegate?

    /// 焦点在侧栏行上按下 Menu 时回调（用于收起侧栏）。
    /// 必须在最深层（聚焦视图）消费按键，才能保证事件不再冒泡到系统触发退到主页。
    var onMenuPressed: (() -> Void)?

    /// 侧栏材质：tvOS 26 起用官方 Liquid Glass，更早的系统退回系统模糊。
    /// 官方文档：`UIGlassEffect` 可用性 tvOS 26.0+，`Style` 只有 `.clear` / `.regular`。
    /// 自绘半透明白/描边这种"仿玻璃"从这里开始不再使用。
    private static func sidebarMaterial() -> UIVisualEffect {
        if #available(tvOS 26.0, *) {
            return UIGlassEffect(style: .regular)
        }
        return UIBlurEffect(style: .dark)
    }

    private lazy var blurEffectView = UIVisualEffectView(effect: Self.sidebarMaterial())
    private let stackView = UIStackView()
    private var rows: [SidebarRow] = []

    private(set) var entries: [SidebarEntry]

    init(entries: [SidebarEntry]) {
        self.entries = entries
        super.init(frame: .zero)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        translatesAutoresizingMaskIntoConstraints = false
        blurEffectView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(blurEffectView)
        NSLayoutConstraint.activate([
            blurEffectView.leadingAnchor.constraint(equalTo: leadingAnchor),
            blurEffectView.trailingAnchor.constraint(equalTo: trailingAnchor),
            blurEffectView.topAnchor.constraint(equalTo: topAnchor),
            blurEffectView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        stackView.axis = .vertical
        stackView.spacing = 12
        stackView.translatesAutoresizingMaskIntoConstraints = false
        blurEffectView.contentView.addSubview(stackView)
        NSLayoutConstraint.activate([
            stackView.leadingAnchor.constraint(equalTo: blurEffectView.contentView.leadingAnchor, constant: 24),
            stackView.trailingAnchor.constraint(equalTo: blurEffectView.contentView.trailingAnchor, constant: -24),
            stackView.topAnchor.constraint(equalTo: blurEffectView.contentView.topAnchor,
                                            constant: AppConfig.Sidebar.topInset),
            stackView.bottomAnchor.constraint(lessThanOrEqualTo: blurEffectView.contentView.bottomAnchor,
                                               constant: -AppConfig.Sidebar.bottomInset)
        ])

        entries.forEach { entry in
            let row = SidebarRow(entry: entry)
            row.onSelect = { [weak self] in
                guard let self else { return }
                self.delegate?.sidebar(self, didSelect: entry)
            }
            row.onMenu = { [weak self] in
                self?.onMenuPressed?()
            }
            rows.append(row)
            stackView.addArrangedSubview(row)
            row.heightAnchor.constraint(equalToConstant: AppConfig.Sidebar.rowHeight).isActive = true
        }
    }

    /// 按 action 高亮当前对应条目（从内容页弹回侧栏时定位）。
    func highlight(action: String) {
        rows.forEach { $0.isSelected = ($0.entry.action == action) }
    }

    /// 首行（侧栏唤出后的默认落点）。
    var firstRow: UIView? { rows.first }
}

// MARK: - 侧栏行

final class SidebarRow: UIButton {

    let entry: SidebarEntry
    var onSelect: (() -> Void)?
    /// Menu 键（返回）回调：在本行消费，避免事件冒泡到系统退到主页。
    var onMenu: (() -> Void)?

    private let iconView = UIImageView()
    private let textLabel = UILabel()

    init(entry: SidebarEntry) {
        self.entry = entry
        super.init(frame: .zero)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        backgroundColor = .clear

        let config = UIImage.SymbolConfiguration(textStyle: .title2)
        iconView.image = UIImage(systemName: entry.systemImage, withConfiguration: config)
        iconView.tintColor = .secondaryLabel
        iconView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(iconView)

        textLabel.text = entry.title
        textLabel.font = .systemFont(ofSize: 26, weight: .medium)
        textLabel.textColor = .label
        textLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(textLabel)

        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 32),
            iconView.heightAnchor.constraint(equalToConstant: 32),
            textLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 16),
            textLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            textLabel.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])

        addTarget(self, action: #selector(handleSelect), for: .primaryActionTriggered)
    }

    /// tvOS 焦点：用 canBecomeFocused 声明可聚焦（tvOS 无 isFocusable 属性）。
    override var canBecomeFocused: Bool { true }

    /// 在聚焦视图处消费 Menu 键，避免事件冒泡到系统触发退到主页。
    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if presses.contains(where: { $0.type == .menu }) {
            onMenu?()
            return
        }
        super.pressesBegan(presses, with: event)
    }

    @objc private func handleSelect() {
        onSelect?()
    }

    override var isSelected: Bool {
        didSet {
            backgroundColor = isSelected ? UIColor.white.withAlphaComponent(0.12) : .clear
        }
    }

    override func didUpdateFocus(in context: UIFocusUpdateContext,
                                 with coordinator: UIFocusAnimationCoordinator) {
        coordinator.addCoordinatedAnimations({
            self.iconView.tintColor = self.isFocused ? .label : .secondaryLabel
        }, completion: nil)
    }
}
