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

            yearBar.trailingAnchor.constraint(equalTo: view.trailingAnchor,
                                              constant: -AppConfig.Grid.sideInset),
            yearBar.topAnchor.constraint(equalTo: view.topAnchor,
                                         constant: AppConfig.Grid.topInset)
        ])
    }

    private func setupCollection() {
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
        // 关闭安全区自动内边距：几何只由 section insets 决定，避免整体右移。
        collectionView.contentInsetAdjustmentBehavior = .never
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(collectionView)

        NSLayoutConstraint.activate([
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.topAnchor.constraint(equalTo: yearBar.bottomAnchor, constant: 16),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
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
}

// MARK: - 预取（需求文档 §4.5）

extension TimelineViewController: UICollectionViewDataSourcePrefetching {

    func collectionView(_ collectionView: UICollectionView,
                        prefetchItemsAt indexPaths: [IndexPath]) {
        for indexPath in indexPaths {
            guard let item = viewModel.item(at: indexPath) else { continue }
            MediaLoader.shared.preload(url: item.thumbnailURL,
                                        maxPixelSize: AppConfig.Media.tileMaxPixel)
        }
    }

    func collectionView(_ collectionView: UICollectionView,
                        cancelPrefetchingForItemsAt indexPaths: [IndexPath]) {
        // 预取仅预热缓存，没有独立请求句柄需要取消。
    }
}