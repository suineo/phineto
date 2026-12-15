import UIKit

/// 根容器：内容区 + 叠加侧栏。
///
/// 导航规则（需求 R2/R4）：
///   - 侧栏默认隐藏，按 Menu 或上滑唤出；右滑 / Menu / 选中条目收起
///   - 图库 / 最近添加：直接进时间流
///   - 地点 / 人物 / 相册 / 智能分类 / 媒体类型：先进二级分类网格，点条目直接进时间流
///   - 不设中间分级；无退出程序面板
final class RootContainer: UIViewController {

    private let repository: LibraryRepository
    private let sidebar: SidebarView
    private let contentContainer = UIView()

    private var currentContent: UIViewController?
    private var currentMenuAction = SidebarEntry.gallery.action

    private var sidebarLeading: NSLayoutConstraint!
    private var sidebarOpen = false
    /// 内容左边缘的焦点导引：从最左列继续向左滑，焦点落到侧栏并自动展开。
    private let sidebarFocusGuide = UIFocusGuide()

    init(repository: LibraryRepository) {
        self.repository = repository
        self.sidebar = SidebarView(entries: SidebarEntry.defaults)
        super.init(nibName: nil, bundle: nil)
        sidebar.delegate = self
        // 焦点在侧栏行上按 Menu：由行自己消费并回调这里收起。
        // 在聚焦视图处吃掉按键，才不会同时被系统当成"退到主页"。
        sidebar.onMenuPressed = { [weak self] in
            self?.closeSidebar()
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        contentContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(contentContainer)
        NSLayoutConstraint.activate([
            contentContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            contentContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            contentContainer.topAnchor.constraint(equalTo: view.topAnchor),
            contentContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        sidebar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(sidebar)
        sidebarLeading = sidebar.leadingAnchor.constraint(equalTo: view.leadingAnchor,
                                                          constant: -AppConfig.Sidebar.width)
        NSLayoutConstraint.activate([
            sidebarLeading,
            sidebar.topAnchor.constraint(equalTo: view.topAnchor),
            sidebar.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            sidebar.widthAnchor.constraint(equalToConstant: AppConfig.Sidebar.width)
        ])

        showGallery()
        setupSidebarFocusGuide()
    }

    /// 侧栏贴最左侧，靠焦点向左进入展开（对齐 Apple TV app 的原生范式）。
    private func setupSidebarFocusGuide() {
        view.addLayoutGuide(sidebarFocusGuide)
        NSLayoutConstraint.activate([
            sidebarFocusGuide.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sidebarFocusGuide.widthAnchor.constraint(equalToConstant: 1),
            sidebarFocusGuide.topAnchor.constraint(equalTo: view.topAnchor),
            sidebarFocusGuide.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        if let row = sidebar.firstRow {
            sidebarFocusGuide.preferredFocusEnvironments = [row]
        }
    }

    // MARK: - 侧栏开合

    /// 统一开合入口：动画交给焦点协调器，避免"焦点已动、界面还没滑"。
    private func setSidebar(open: Bool, coordinator: UIFocusAnimationCoordinator?) {
        guard sidebarOpen != open else { return }
        sidebarOpen = open
        sidebarLeading.constant = open ? 0 : -AppConfig.Sidebar.width
        let animations = { self.view.layoutIfNeeded() }
        if let coordinator {
            coordinator.addCoordinatedAnimations(animations, completion: nil)
        } else {
            UIView.animate(withDuration: 0.25, delay: 0, options: [.curveEaseOut],
                           animations: animations)
        }
    }

    private func openSidebar() {
        setSidebar(open: true, coordinator: nil)
        sidebar.highlight(action: currentMenuAction)
        setNeedsFocusUpdate()
        updateFocusIfNeeded()
    }

    private func closeSidebar() {
        setSidebar(open: false, coordinator: nil)
        setNeedsFocusUpdate()
        updateFocusIfNeeded()
    }

    // MARK: - 焦点联动

    override func didUpdateFocus(in context: UIFocusUpdateContext,
                                 with coordinator: UIFocusAnimationCoordinator) {
        super.didUpdateFocus(in: context, with: coordinator)

        let nextInSidebar = context.nextFocusedView?.isDescendant(of: sidebar) ?? false
        let prevInSidebar = context.previouslyFocusedView?.isDescendant(of: sidebar) ?? false

        if nextInSidebar && !sidebarOpen {
            sidebar.highlight(action: currentMenuAction)
            setSidebar(open: true, coordinator: coordinator)
        } else if prevInSidebar && !nextInSidebar && sidebarOpen {
            setSidebar(open: false, coordinator: coordinator)
        }
    }

    // MARK: - 导航

    private func showGallery() {
        show(scope: .all())
    }

    private func showRecent() {
        show(scope: .recent())
    }

    private func showCategories(action: String) {
        let vc = CategoryGridViewController(repository: repository, action: action)
        vc.onPickCategory = { [weak self] category in
            self?.openCategory(category)
        }
        embed(vc, in: contentContainer)
        currentContent = vc
        currentMenuAction = action
    }

    private func show(scope: TimelineScope) {
        let vc = TimelineViewController(repository: repository, scope: scope)
        vc.onOpenDetail = { [weak self] item in
            self?.openDetail(item)
        }
        embed(vc, in: contentContainer)
        currentContent = vc
        currentMenuAction = scope.menuAction
    }

    private func openCategory(_ category: CategoryItem) {
        let scope: TimelineScope
        switch category.kind {
        case .place:
            scope = .place(country: category.country, city: category.city)
        case .person:
            scope = .person(id: category.personId ?? -1, name: category.title)
        case .album:
            scope = .album(id: category.albumId ?? -1, name: category.title)
        case .smart, .mediaType:
            scope = .category(title: category.title, path: category.path, body: category.body)
        }
        show(scope: scope)
    }

    private func openDetail(_ item: MediaItem) {
        let detail = DetailViewController(item: item)
        detail.modalPresentationStyle = .fullScreen
        present(detail, animated: true)
    }

    // MARK: - 子控制器挂载

    private func embed(_ child: UIViewController, in container: UIView) {
        currentContent?.willMove(toParent: nil)
        currentContent?.view.removeFromSuperview()
        currentContent?.removeFromParent()

        addChild(child)
        child.view.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(child.view)
        NSLayoutConstraint.activate([
            child.view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            child.view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            child.view.topAnchor.constraint(equalTo: container.topAnchor),
            child.view.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
        child.didMove(toParent: self)
    }

    // MARK: - 焦点与按键

    override var preferredFocusEnvironments: [UIFocusEnvironment] {
        if sidebarOpen {
            return [sidebar]
        }
        return currentContent?.preferredFocusEnvironments ?? []
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        guard let press = presses.first else {
            super.pressesBegan(presses, with: event)
            return
        }
        // 根页面按 Menu 唤出侧栏；侧栏开着按 Menu 收起。
        // 【待真机验证：tvOS Menu 键在 responder 链上的拦截行为】
        if press.type == .menu {
            sidebarOpen ? closeSidebar() : openSidebar()
            return
        }
        super.pressesBegan(presses, with: event)
    }
}

// MARK: - SidebarViewDelegate

extension RootContainer: SidebarViewDelegate {

    func sidebar(_ sidebar: SidebarView, didSelect entry: SidebarEntry) {
        closeSidebar()
        if entry.action == SidebarEntry.gallery.action {
            showGallery()
        } else if entry.action == SidebarEntry.recent.action {
            showRecent()
        } else if entry.action == SidebarEntry.places.action {
            showCategories(action: SidebarEntry.places.action)
        } else if entry.action == SidebarEntry.people.action {
            showCategories(action: SidebarEntry.people.action)
        } else if entry.action == SidebarEntry.albums.action {
            showCategories(action: SidebarEntry.albums.action)
        } else if entry.action == SidebarEntry.smart.action {
            showCategories(action: SidebarEntry.smart.action)
        } else if entry.action == SidebarEntry.mediaTypes.action {
            showCategories(action: SidebarEntry.mediaTypes.action)
        } else if entry.action == SidebarEntry.settings.action {
            ToastHUD.show("设置页待接入")
        }
    }
}
