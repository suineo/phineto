import UIKit

/// 编译验证 + 焦点手感 demo。
///
/// 几何完全照搬 Android 版：4 列、瓦片 444×225、间距 12、左右各 54，
/// 加起来正好 1920×1080（tvOS 的逻辑分辨率就是 1920×1080，scale = 1）。
///
/// 这一版**只做两件事**：
///   1. 证明这套工程结构能在 Xcode / GitHub Actions 上编译过
///   2. 在真机上摸一下「只缩放、不叠任何光晕」的焦点手感
///
/// 刻意没做的事：系统默认焦点光晕的抑制、网络层、自签证书信任。
/// 那三件各自都会引入新的失败点，按「一次只动一类改动」的原则放到后面。
final class RootViewController: UIViewController {

    private let tileW: CGFloat = 444
    private let tileH: CGFloat = 225
    private let gap: CGFloat = 12
    private let sideInset: CGFloat = 54

    private let backdrop = CAGradientLayer()
    private let heading = UILabel()

    private lazy var collectionView: UICollectionView = {
        let cv = UICollectionView(frame: .zero, collectionViewLayout: makeLayout())
        cv.backgroundColor = .clear
        cv.register(PosterCell.self, forCellWithReuseIdentifier: PosterCell.reuseID)
        cv.dataSource = self
        cv.remembersLastFocusedIndexPath = true
        cv.translatesAutoresizingMaskIntoConstraints = false
        return cv
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        // 135° 渐变底，亮部在左上（对齐 Android 版 Backdrop）
        backdrop.colors = [
            UIColor(white: 0.15, alpha: 1).cgColor,
            UIColor(white: 0.04, alpha: 1).cgColor
        ]
        backdrop.startPoint = CGPoint(x: 0, y: 0)
        backdrop.endPoint = CGPoint(x: 1, y: 1)
        view.layer.addSublayer(backdrop)

        heading.text = "Phineto · 编译通过"
        heading.font = .systemFont(ofSize: 34, weight: .semibold)
        heading.textColor = UIColor(white: 1, alpha: 0.92)
        heading.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(heading)

        view.addSubview(collectionView)

        NSLayoutConstraint.activate([
            heading.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: sideInset),
            heading.topAnchor.constraint(equalTo: view.topAnchor, constant: 56),

            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.topAnchor.constraint(equalTo: view.topAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        backdrop.frame = view.bounds
    }

    /// 首次进入就把焦点交给网格（对齐 Android 版「进页即落焦点」）
    override var preferredFocusEnvironments: [UIFocusEnvironment] {
        return [collectionView]
    }

    private func makeLayout() -> UICollectionViewLayout {
        let item = NSCollectionLayoutItem(
            layoutSize: NSCollectionLayoutSize(widthDimension: .absolute(tileW),
                                               heightDimension: .absolute(tileH)))

        let group = NSCollectionLayoutGroup.horizontal(
            layoutSize: NSCollectionLayoutSize(widthDimension: .absolute(tileW * 4 + gap * 3),
                                               heightDimension: .absolute(tileH)),
            subitem: item,
            count: 4)
        group.interItemSpacing = .fixed(gap)

        let section = NSCollectionLayoutSection(group: group)
        section.interGroupSpacing = gap
        // top 120 给标题让位；左右 54 让 4 列正好铺满 1920
        section.contentInsets = NSDirectionalEdgeInsets(top: 120, leading: sideInset,
                                                        bottom: 80, trailing: sideInset)

        return UICollectionViewCompositionalLayout(section: section)
    }
}

extension RootViewController: UICollectionViewDataSource {

    func collectionView(_ collectionView: UICollectionView,
                        numberOfItemsInSection section: Int) -> Int {
        return 60
    }

    func collectionView(_ collectionView: UICollectionView,
                        cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: PosterCell.reuseID,
                                                     for: indexPath)
        if let poster = cell as? PosterCell {
            poster.configure(index: indexPath.item)
        }
        return cell
    }
}

/// 单张瓦片。视觉规范与 Android 版封板参数一致：
/// 圆角 16 + 连续曲率（continuous）、1pt 白 20% 描边、焦点只做 1.08 缩放。
final class PosterCell: UICollectionViewCell {

    static let reuseID = "PosterCell"

    private let label = UILabel()
    private let shade = CAGradientLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)

        contentView.backgroundColor = UIColor(white: 0.22, alpha: 1)
        contentView.layer.cornerRadius = 16
        // 连续曲率：这就是 tvOS / macOS 的原生圆角曲线，
        // 结构上不会出现「描边跑到圆角外侧」那种杂线（Android 版那个问题的根因）
        contentView.layer.cornerCurve = .continuous
        contentView.layer.borderWidth = 1.0 / UIScreen.main.scale
        contentView.layer.borderColor = UIColor(white: 1, alpha: 0.2).cgColor
        contentView.layer.masksToBounds = true

        shade.colors = [
            UIColor(white: 1, alpha: 0.10).cgColor,
            UIColor(white: 0, alpha: 0.05).cgColor
        ]
        shade.startPoint = CGPoint(x: 0, y: 0)
        shade.endPoint = CGPoint(x: 1, y: 1)
        contentView.layer.addSublayer(shade)

        label.font = .systemFont(ofSize: 28, weight: .medium)
        label.textColor = UIColor(white: 1, alpha: 0.85)
        label.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(label)

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 18),
            label.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -16)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        shade.frame = contentView.bounds
    }

    func configure(index: Int) {
        label.text = String(format: "%02d", index + 1)
        // 让占位块有个稳定的色相差异，方便肉眼判断焦点落在哪一格
        let hue = CGFloat(index % 12) / 12.0
        contentView.backgroundColor = UIColor(hue: hue, saturation: 0.28, brightness: 0.34, alpha: 1)
    }

    /// 焦点表达：只缩放，不叠加白光也不压暗（Android 版已封板）
    override func didUpdateFocus(in context: UIFocusUpdateContext,
                                 with coordinator: UIFocusAnimationCoordinator) {
        coordinator.addCoordinatedAnimations({
            if self.isFocused {
                self.transform = CGAffineTransform(scaleX: 1.08, y: 1.08)
                self.contentView.layer.borderColor = UIColor(white: 1, alpha: 0.45).cgColor
            } else {
                self.transform = .identity
                self.contentView.layer.borderColor = UIColor(white: 1, alpha: 0.2).cgColor
            }
        }, completion: nil)
    }
}