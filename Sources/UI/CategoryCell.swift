import UIKit

/// 二级分类瓦片：封面 + 标题 + 条数副标题。
final class CategoryCell: UICollectionViewCell {

    static let reuseID = "CategoryCell"

    private let imageView = UIImageView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private var currentURL: URL?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        contentView.clipsToBounds = false
        clipsToBounds = false
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        // 与时间流瓦片同一套焦点语言：交回系统，才有视差与高光。
        imageView.adjustsImageWhenAncestorFocused = true
        imageView.masksFocusEffectToContents = true
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = TimelineCell.cornerRadius
        imageView.layer.cornerCurve = .continuous
        imageView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(imageView)

        titleLabel.font = .systemFont(ofSize: 24, weight: .medium)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(titleLabel)

        subtitleLabel.font = .systemFont(ofSize: 18, weight: .regular)
        subtitleLabel.textColor = .secondaryLabel
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(subtitleLabel)

        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            imageView.heightAnchor.constraint(equalTo: contentView.heightAnchor, multiplier: 0.72),

            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 4),
            titleLabel.topAnchor.constraint(equalTo: imageView.bottomAnchor, constant: 10),
            subtitleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 4),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2)
        ])
    }

    func configure(item: CategoryItem) {
        currentURL = item.coverURL

        let hue = abs(item.id.hashValue) % 12
        imageView.backgroundColor = UIColor(hue: CGFloat(hue) / 12.0,
                                             saturation: 0.28,
                                             brightness: 0.34,
                                             alpha: 1)

        titleLabel.text = item.title
        subtitleLabel.text = item.subtitle

        if let url = item.coverURL {
            let maxPixel = ScreenMetrics.tileMaxPixel
            if let hit = MediaLoader.shared.cachedImage(for: url, maxPixelSize: maxPixel) {
                imageView.image = hit
            } else {
                imageView.image = nil
                MediaLoader.shared.load(url: url, maxPixelSize: maxPixel) { [weak self] image in
                    guard let self, self.currentURL == url else { return }
                    self.imageView.image = image
                }
            }
        } else {
            imageView.image = nil
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageView.image = nil
        titleLabel.text = nil
        subtitleLabel.text = nil
        currentURL = nil
    }
}
