import UIKit

/// 时间流页面：顶部年份长胶囊 + 按日分段的 4 列瓦片网格。
///
/// 需求 R1：登录后默认当年时间流；R4：二级分类点进来直接是时间流，不设中间分级。
/// 状态与分页在 `TimelineViewModel`，这里只做布局、焦点、复用。
final class TimelineViewController: UIViewController {

    var onOpenDetail: ((MediaItem) -> Void)?

    private let viewModel: TimelineViewModel

    private let titleLabel = UILabel()
    private let yearBar = UISegmentedControl()
    private var collectionView: UICollectionView!
    private let gridContainer = UIView()
    private var geometryHUD: DebugGeometryHUD?
    /// 聚焦后延迟预取详情图的待执行任务（连按方向键时不断取消重建）。
    private var focusPrefetch: DispatchWorkItem?
    private let emptyLabel = UILabel()

    init(repository: LibraryRepository, scope: TimelineScope) {
        self.viewModel = TimelineViewModel(repository: repository, scope: scope)
        super.init(nibName: nil, bundle: nil)

        viewModel.onChange = { [weak self] in self?.applyData() }
        viewModel.onError = { error in
            ToastHUD.show("加载失败：\((error as NSError).code)")
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        setupHeader()
        setupCollection()
        setupEmptyState()
        viewModel.load()
    }

    // MARK: - 布局

    private func setupHeader() {
        titleLabel.text = viewModel.scope.label
        titleLabel.font = .systemFont(ofSize: 30, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(titleLabel)

        for (index, year) in viewModel.availableYears.enumerated() {
            yearBar.insertSegment(withTitle: "\(year)", at: index, animated: false)
        }
        if let index = viewModel.availableYears.firstIndex(of: viewModel.selectedYear) {
            yearBar.selectedSegmentIndex = index
        }
        yearBar.addTarget(self, action: #selector(yearChanged), for: .valueChanged)
        yearBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(yearBar)

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor,
                                                constant: AppConfig.Grid.sideInset),
            titleLabel.centerYAnchor.constraint(equalTo: yearBar.centerYAnchor),

            // 年份胶囊居中（对齐参考客户端的长条胶囊观感），不再贴右边。
            yearBar.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            yearBar.topAnchor.constraint(equalTo: view.topAnchor,
                                         constant: AppConfig.Grid.topInset)
        ])
    }

    private func setupCollection() {
        // 水平位置只由这个容器决定：贴 80/80，内部网格零左右 inset。
        gridContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(gridContainer)

        collectionView = UICollectionView(frame: .zero,
                                          collectionViewLayout: TimelineLayout.makeTimelineLayout())
        collectionView.backgroundColor = .clear
        collectionView.register(TimelineCell.self, forCellWithReuseIdentifier: TimelineCell.reuseID)
        collectionView.register(TimelineDayHeaderView.self,
                                forSupplementaryViewOfKind: TimelineLayout.dayHeaderKind,
                                withReuseIdentifier: TimelineDayHeaderView.reuseID)
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.prefetchDataSource = self
        collectionView.remembersLastFocusedIndexPath = true
        // 三件套：关掉安全区自动内边距、关掉边距外扩、内容 inset 归零。
        collectionView.contentInsetAdjustmentBehavior = .never
        collectionView.insetsLayoutMarginsFromSafeArea = false
        collectionView.layoutMargins = .zero
        collectionView.contentInset = .zero
        // 焦点放大是系统在 cell 之外画的浮动层，collection view 自己裁边界就会
        // 把最左列的左边两个圆角、最右列的右边两个圆角切掉（真机复现过）。
        // 关闭裁剪比"往外扩 30pt 留白"更直接，两者同时存在也不冲突。
        collectionView.clipsToBounds = false
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        gridContainer.addSubview(collectionView)

        let side = AppConfig.Grid.sideInset - TimelineLayout.focusBleed
        NSLayoutConstraint.activate([
            gridContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: side),
            gridContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -side),
            gridContainer.topAnchor.constraint(equalTo: yearBar.bottomAnchor, constant: 16),
            gridContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            collectionView.leadingAnchor.constraint(equalTo: gridContainer.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: gridContainer.trailingAnchor),
            collectionView.topAnchor.constraint(equalTo: gridContainer.topAnchor),
            collectionView.bottomAnchor.constraint(equalTo: gridContainer.bottomAnchor)
        ])

        if AppConfig.Debug.geometryHUD {
            geometryHUD = DebugGeometryHUD.attach(to: view)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // 兜底：内容不比容器宽时，不许留下任何横向偏移。
        if collectionView.contentSize.width <= collectionView.bounds.width + 0.5,
           collectionView.contentOffset.x != 0 {
            collectionView.contentOffset.x = 0
        }
        refreshGeometryHUD()
    }

    private func refreshGeometryHUD() {
        guard let hud = geometryHUD else { return }
        let cells = collectionView.indexPathsForVisibleItems
            .sorted { $0.item < $1.item }
            .compactMap { collectionView.cellForItem(at: $0)?.frame }
        hud.refresh(host: view,
                    gridFrame: gridContainer.frame,
                    collectionFrame: collectionView.frame,
                    offset: collectionView.contentOffset,
                    contentSize: collectionView.contentSize,
                    insets: collectionView.contentInset,
                    cellFrames: cells,
                    count: viewModel.itemCount)
    }

    private func setupEmptyState() {
        emptyLabel.text = "这一年还没有内容"
        emptyLabel.font = .systemFont(ofSize: 28, weight: .medium)
        emptyLabel.textColor = .secondaryLabel
        emptyLabel.textAlignment = .center
        emptyLabel.isHidden = true
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(emptyLabel)

        NSLayoutConstraint.activate([
            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    // MARK: - 数据

    private func applyData() {
        collectionView.reloadData()
        collectionView.collectionViewLayout.invalidateLayout()
        emptyLabel.isHidden = !viewModel.days.isEmpty
        if let index = viewModel.availableYears.firstIndex(of: viewModel.selectedYear) {
            yearBar.selectedSegmentIndex = index
        }
    }

    @objc private func yearChanged() {
        let index = yearBar.selectedSegmentIndex
        guard index >= 0, index < viewModel.availableYears.count else { return }
        viewModel.load(year: viewModel.availableYears[index])
    }

    override var preferredFocusEnvironments: [UIFocusEnvironment] {
        [collectionView]
    }
}

// MARK: - 数据源

extension TimelineViewController: UICollectionViewDataSource {

    func numberOfSections(in collectionView: UICollectionView) -> Int {
        viewModel.days.count
    }

    func collectionView(_ collectionView: UICollectionView,
                        numberOfItemsInSection section: Int) -> Int {
        viewModel.days[section].items.count
    }

    func collectionView(_ collectionView: UICollectionView,
                        cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: TimelineCell.reuseID, for: indexPath)
        guard let timelineCell = cell as? TimelineCell,
              let item = viewModel.item(at: indexPath) else { return cell }
        timelineCell.configure(item: item)
        // 滚到接近末尾自动续拉下一页（否则会在 11 月底断流）。
        viewModel.loadMoreIfNeeded(section: indexPath.section)
        return timelineCell
    }

    func collectionView(_ collectionView: UICollectionView,
                        viewForSupplementaryElementOfKind kind: String,
                        at indexPath: IndexPath) -> UICollectionReusableView {
        guard kind == TimelineLayout.dayHeaderKind else {
            return UICollectionReusableView()
        }
        let header = collectionView.dequeueReusableSupplementaryView(
            ofKind: kind,
            withReuseIdentifier: TimelineDayHeaderView.reuseID,
            for: indexPath)
        (header as? TimelineDayHeaderView)?.configure(day: viewModel.days[indexPath.section])
        return header
    }
}

// MARK: - 代理

extension TimelineViewController: UICollectionViewDelegate {

    func collectionView(_ collectionView: UICollectionView,
                        didSelectItemAt indexPath: IndexPath) {
        guard let item = viewModel.item(at: indexPath) else { return }
        onOpenDetail?(item)
    }

    /// 焦点在某个瓦片上停留 350ms，就当作"马上要打开它"：
    /// m 档按瓦片尺寸解码预热（万一详情页第一帧要用），
    /// o 档只把字节拉进磁盘、**不解码** —— 原图十几 MB，逐张解 3840px
    /// 会在列表里抢 CPU，而进详情时从磁盘读一次、解一次就够。
    func collectionView(_ collectionView: UICollectionView,
                        didUpdateFocusIn context: UICollectionViewFocusUpdateContext,
                        with coordinator: UIFocusAnimationCoordinator) {
        guard let indexPath = context.nextFocusedIndexPath,
              let item = viewModel.item(at: indexPath) else { return }

        focusPrefetch?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard self != nil else { return }
            // o 档：只下字节，走详情会话，和网格缩略图不抢连接。
            MediaLoader.shared.prefetchBytes(url: item.mediaURL, priority: .detail)
        }
        focusPrefetch = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }
}

// MARK: - 预取（需求文档 §4.5）

extension TimelineViewController: UICollectionViewDataSourcePrefetching {

    func collectionView(_ collectionView: UICollectionView,
                        prefetchItemsAt indexPaths: [IndexPath]) {
        for indexPath in indexPaths {
            guard let item = viewModel.item(at: indexPath) else { continue }
            MediaLoader.shared.preload(url: item.thumbnailURL,
                                        maxPixelSize: ScreenMetrics.tileMaxPixel,
                                        aspect: AppConfig.Grid.tileAspect,
                                        cornerRadius: TimelineCell.cornerRadiusInPixels)
        }
    }

    func collectionView(_ collectionView: UICollectionView,
                        cancelPrefetchingForItemsAt indexPaths: [IndexPath]) {
        // 预取仅预热缓存，没有独立请求句柄需要取消。
    }
}