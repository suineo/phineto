import UIKit

/// 日期分段头：一行日期 + 一行条数。
///
/// tvOS 时间流的日期头是系统的列表分组范式：不参与焦点，
/// 只用语义色，不画卡片、不写阴影（需求文档 R5 之外唯一的信息叠层）。
final class TimelineDayHeaderView: UICollectionReusableView {

    static let reuseID = "TimelineDayHeaderView"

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
        titleLabel.font = .systemFont(ofSize: 30, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        countLabel.font = .systemFont(ofSize: 20, weight: .regular)
        countLabel.textColor = .secondaryLabel
        countLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(countLabel)

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor),
            titleLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),

            countLabel.leadingAnchor.constraint(equalTo: titleLabel.trailingAnchor, constant: 12),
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