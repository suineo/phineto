import UIKit

/// 日期分段头：一行日期 + 一行条数。
///
/// tvOS 时间流的日期头是系统的列表分组范式：不参与焦点，只用语义色，
/// 不画卡片、不写阴影。
///
/// 2026-12-16：配合 `pinToVisibleBounds`（官方吸顶开关）补一层不透明底。
/// 钉住之后瓦片会从日头下面穿过去，没有底色就会看见半截照片压着日期文字。
/// 底衬下方再接一段 20pt 黑色→透明渐变，避免出现生硬的横切边。
final class TimelineDayHeaderView: UICollectionReusableView {

    static let reuseID = "TimelineDayHeaderView"

    private let backdrop = UIView()
    private let fadeView = UIView()
    private let fadeLayer = CAGradientLayer()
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

        backdrop.backgroundColor = .black
        backdrop.translatesAutoresizingMaskIntoConstraints = false
        addSubview(backdrop)

        fadeLayer.colors = [UIColor.black.cgColor,
                            UIColor.black.withAlphaComponent(0).cgColor]
        fadeLayer.locations = [0, 1]
        fadeView.layer.addSublayer(fadeLayer)
        fadeView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(fadeView)

        titleLabel.font = .systemFont(ofSize: 30, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        countLabel.font = .systemFont(ofSize: 20, weight: .regular)
        countLabel.textColor = .secondaryLabel
        countLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(countLabel)

        NSLayoutConstraint.activate([
            backdrop.leadingAnchor.constraint(equalTo: leadingAnchor),
            backdrop.trailingAnchor.constraint(equalTo: trailingAnchor),
            backdrop.topAnchor.constraint(equalTo: topAnchor),
            backdrop.bottomAnchor.constraint(equalTo: bottomAnchor),

            fadeView.leadingAnchor.constraint(equalTo: leadingAnchor),
            fadeView.trailingAnchor.constraint(equalTo: trailingAnchor),
            fadeView.topAnchor.constraint(equalTo: bottomAnchor),
            fadeView.heightAnchor.constraint(equalToConstant: 20),

            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor),
            titleLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),

            countLabel.leadingAnchor.constraint(equalTo: titleLabel.trailingAnchor, constant: 12),
            countLabel.lastBaselineAnchor.constraint(equalTo: titleLabel.lastBaselineAnchor)
        ])
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // 渐变层不参与 Auto Layout，尺寸跟随 fadeView。
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        fadeLayer.frame = fadeView.bounds
        CATransaction.commit()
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