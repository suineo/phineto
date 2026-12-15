import UIKit

/// 日期分段头：日期 + 条数，做成一个贴在左上角的小胶囊。
///
/// 演进说明（真机两轮反馈）：
///   - 第一版把日头做成整行不透明黑底，钉住后等于在顶部吃掉一整条，
///     瓦片被挡在后面看不见 —— 用户当场否掉。
///   - 官方在 tvOS 上给分区头用的材质是 `UIVisualEffectView` + `UIBlurEffect`，
///     不是纯色块。所以这里改成「只在文字背后放一块系统材质胶囊」：
///     空间只占文字那么大，其余区域完全透明，瓦片该露的还是露。
///   - 吸顶仍然用官方 `pinToVisibleBounds`，不写任何手写吸附逻辑。
final class TimelineDayHeaderView: UICollectionReusableView {

    static let reuseID = "TimelineDayHeaderView"

    /// 胶囊高 40，日头槽位 44，留 4pt 余量。
    private static let chipHeight: CGFloat = 40

    private let chip = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
    private let titleLabel = UILabel()
    private let countLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        backgroundColor = .clear
        clipsToBounds = false

        chip.layer.cornerRadius = Self.chipHeight / 2
        chip.layer.cornerCurve = .continuous
        chip.clipsToBounds = true
        chip.translatesAutoresizingMaskIntoConstraints = false
        addSubview(chip)

        titleLabel.font = .systemFont(ofSize: 24, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        chip.contentView.addSubview(titleLabel)

        countLabel.font = .systemFont(ofSize: 18, weight: .regular)
        countLabel.textColor = .secondaryLabel
        countLabel.translatesAutoresizingMaskIntoConstraints = false
        chip.contentView.addSubview(countLabel)

        NSLayoutConstraint.activate([
            chip.leadingAnchor.constraint(equalTo: leadingAnchor),
            chip.centerYAnchor.constraint(equalTo: centerYAnchor),
            chip.heightAnchor.constraint(equalToConstant: Self.chipHeight),

            titleLabel.leadingAnchor.constraint(equalTo: chip.contentView.leadingAnchor, constant: 18),
            titleLabel.centerYAnchor.constraint(equalTo: chip.contentView.centerYAnchor),

            countLabel.leadingAnchor.constraint(equalTo: titleLabel.trailingAnchor, constant: 10),
            countLabel.trailingAnchor.constraint(equalTo: chip.contentView.trailingAnchor, constant: -18),
            countLabel.lastBaselineAnchor.constraint(equalTo: titleLabel.lastBaselineAnchor)
        ])
    }

    func configure(day: TimelineDay) {
        titleLabel.text = day.title
        countLabel.text = day.subtitle
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        titleLabel.text = nil
        countLabel.text = nil
    }
}