import UIKit

/// 二级分类网格：地点 / 人物 / 相册 / 智能分类 / 媒体类型。
///
/// 点条目直接进入时间流（R4），不设中间分级。
final class CategoryGridViewController: UIViewController {

    var onPickCategory: ((CategoryItem) -> Void)?

    private let repository: LibraryRepository
    private let action: String
    private var items: [CategoryItem] = []
    private var collectionView: UICollectionView!

    init(repository: LibraryRepository, action: String) {
        self.repository = repository
        self.action = action
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        let titleLabel = UILabel()
        titleLabel.text = titleFor(action: action)
        titleLabel.font = .systemFont(ofSize: 30, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(titleLabel)

        collectionView = UICollectionView(frame: .zero,
                                           collectionViewLayout: TimelineLayout.makeCategoryLayout())
        collectionView.backgroundColor = .clear
        collectionView.register(CategoryCell.self, forCellWithReuseIdentifier: CategoryCell.reuseID)
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.remembersLastFocusedIndexPath = true
        // 同时间流：左右位置交给 80/80 的容器，网格内部零 inset。
        collectionView.contentInsetAdjustmentBehavior = .never
        collectionView.insetsLayoutMarginsFromSafeArea = false
        collectionView.layoutMargins = .zero
        collectionView.contentInset = .zero
        collectionView.translatesAutoresizingMaskIntoConstraints = false

        let gridContainer = UIView()
        gridContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(gridContainer)
        gridContainer.addSubview(collectionView)

        let side = AppConfig.Grid.sideInset - TimelineLayout.focusBleed
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor,
                                                constant: AppConfig.Grid.sideInset),
            titleLabel.topAnchor.constraint(equalTo: view.topAnchor, constant: AppConfig.Grid.topInset),

            gridContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: side),
            gridContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -side),
            gridContainer.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 16),
            gridContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            collectionView.leadingAnchor.constraint(equalTo: gridContainer.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: gridContainer.trailingAnchor),
            collectionView.topAnchor.constraint(equalTo: gridContainer.topAnchor),
            collectionView.bottomAnchor.constraint(equalTo: gridContainer.bottomAnchor)
        ])

        loadData()
    }

    private func titleFor(action: String) -> String {
        SidebarEntry.defaults.first { $0.action == action }?.title ?? "分类"
    }

    private func loadData() {
        repository.categories(for: action) { [weak self] result in
            guard let self else { return }
            if case .success(let items) = result {
                self.items = items
                DispatchQueue.main.async {
                    self.collectionView.reloadData()
                }
            }
        }
    }

    override var preferredFocusEnvironments: [UIFocusEnvironment] {
        [collectionView]
    }
}

// MARK: - UICollectionViewDataSource / Delegate

extension CategoryGridViewController: UICollectionViewDataSource, UICollectionViewDelegate {

    func collectionView(_ collectionView: UICollectionView,
                        numberOfItemsInSection section: Int) -> Int {
        items.count
    }

    func collectionView(_ collectionView: UICollectionView,
                        cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: CategoryCell.reuseID, for: indexPath)
        guard let categoryCell = cell as? CategoryCell else { return cell }
        categoryCell.configure(item: items[indexPath.item])
        return categoryCell
    }

    func collectionView(_ collectionView: UICollectionView,
                        didSelectItemAt indexPath: IndexPath) {
        onPickCategory?(items[indexPath.item])
    }
}
