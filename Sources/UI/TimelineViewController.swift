import UIKit

/// 时间流页面：顶部年份长胶囊 + 下方 4 列瓦片网格。
///
/// 需求 R1：登录后默认当年时间流；R4：二级分类点进来直接是时间流，不设中间分级。
/// 布局几何取自 HIG 四列（410×231，横距 40）。
final class TimelineViewController: UIViewController {

    var onOpenDetail: ((MediaItem) -> Void)?

    private let repository: LibraryRepository
    private let scope: TimelineScope

    private var days: [TimelineDay] = []
    private var items: [MediaItem] = []
    private var availableYears: [Int] = []
    private var selectedYear: Int

    private let titleLabel = UILabel()
    private let yearBar = UISegmentedControl()
    private var collectionView: UICollectionView!

    init(repository: LibraryRepository, scope: TimelineScope) {
        self.repository = repository
        self.scope = scope
        self.selectedYear = Calendar.current.component(.year, from: Date())
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        setupHeader()
        setupCollection()
        loadData()
    }

    // MARK: - 布局

    private func setupHeader() {
        titleLabel.text = scope.label
        titleLabel.font = .systemFont(ofSize: 30, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(titleLabel)

        setupYearBar()
        yearBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(yearBar)

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: AppConfig.Grid.sideInset),
            titleLabel.centerYAnchor.constraint(equalTo: yearBar.centerYAnchor),

            yearBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -AppConfig.Grid.sideInset),
            yearBar.topAnchor.constraint(equalTo: view.topAnchor, constant: AppConfig.Grid.topInset)
        ])
    }

    private func setupYearBar() {
        let currentYear = Calendar.current.component(.year, from: Date())
        availableYears = (0..<5).map { currentYear - $0 }.sorted()
        availableYears.forEach {
            yearBar.insertSegment(withTitle: "\($0)", at: yearBar.numberOfSegments, animated: false)
        }
        yearBar.selectedSegmentIndex = availableYears.firstIndex(of: currentYear) ?? 0
        yearBar.addTarget(self, action: #selector(yearChanged), for: .valueChanged)
    }

    private func setupCollection() {
        collectionView = UICollectionView(frame: .zero, collectionViewLayout: TimelineLayout.makeGridLayout())
        collectionView.backgroundColor = .clear
        collectionView.register(TimelineCell.self, forCellWithReuseIdentifier: TimelineCell.reuseID)
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.remembersLastFocusedIndexPath = true
        // 关键：默认 .automatic 会把 tvOS 安全区再次叠到内容上，
        // 导致网格比标题多缩进约 90pt、整体偏右。几何已由 section insets 统一控制。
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

    // MARK: - 数据

    private func loadData() {
        repository.timeline(for: scope, year: selectedYear) { [weak self] result in
            guard let self else { return }
            if case .success(let days) = result {
                self.days = days
                self.items = days.flatMap { $0.items }
                DispatchQueue.main.async {
                    self.collectionView.reloadData()
                }
            }
        }
    }

    @objc private func yearChanged() {
        let idx = yearBar.selectedSegmentIndex
        guard idx < availableYears.count else {
            ToastHUD.show("年份选择待接入")
            return
        }
        selectedYear = availableYears[idx]
        loadData()
    }

    override var preferredFocusEnvironments: [UIFocusEnvironment] {
        [collectionView]
    }
}

// MARK: - UICollectionViewDataSource / Delegate

extension TimelineViewController: UICollectionViewDataSource, UICollectionViewDelegate {

    func collectionView(_ collectionView: UICollectionView,
                        numberOfItemsInSection section: Int) -> Int {
        items.count
    }

    func collectionView(_ collectionView: UICollectionView,
                        cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: TimelineCell.reuseID, for: indexPath)
        guard let timelineCell = cell as? TimelineCell else { return cell }
        timelineCell.configure(item: items[indexPath.item])
        return timelineCell
    }

    func collectionView(_ collectionView: UICollectionView,
                        didSelectItemAt indexPath: IndexPath) {
        onOpenDetail?(items[indexPath.item])
    }
}
