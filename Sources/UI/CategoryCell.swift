import UIKit

/// 二级分类瓦片：封面 + 标题 + 条数副标题。
final class CategoryCell: UICollectionViewCell {

    static let reuseID = "CategoryCell"

    private let placeholder = UIView()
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

        // 封面底衬：与图片同圆角，只用来在加载中/透明角处显色，不构成第二层边框。
        placeholder.layer.cornerRadius = TimelineCell.cornerRadius
        placeholder.layer.cornerCurve = .continuous
        placeholder.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(placeholder)

        // 与时间流瓦片同一套焦点语言：单层图片，圆角烘焙进 alpha，交回系统。
        imageView.adjustsImageWhenAncestorFocused = true
        imageView.masksFocusEffectToContents = true
        imageView.contentMode = .scaleAspectFill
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
            placeholder.topAnchor.constraint(equalTo: contentView.topAnchor),
            placeholder.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            placeholder.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            placeholder.heightAnchor.constraint(equalTo: placeholder.widthAnchor, multiplier: 1 / AppConfig.Grid.tileAspect),

            imageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            imageView.heightAnchor.constraint(equalTo: imageView.widthAnchor, multiplier: 1 / AppConfig.Grid.tileAspect),

            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 4),
            titleLabel.topAnchor.constraint(equalTo: imageView.bottomAnchor, constant: 10),
            subtitleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 4),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2)
        ])
    }

    func configure(item: CategoryItem) {
        currentURL = item.coverURL

        // 底色只画在圆角底衬上；画在 imageView 上会从透明角露出来变成方块。
        let hue = abs(item.id.hashValue) % 12
        placeholder.backgroundColor = UIColor(hue: CGFloat(hue) / 12.0,
                                              saturation: 0.28,
                                              brightness: 0.34,
                                              alpha: 1)
        imageView.backgroundColor = .clear

        titleLabel.text = item.title
        subtitleLabel.text = item.subtitle

        if let url = item.coverURL {
            let maxPixel = ScreenMetrics.tileMaxPixel
            let radius = TimelineCell.cornerRadiusInPixels
            let aspect = AppConfig.Grid.tileAspect
            if let hit = MediaLoader.shared.cachedImage(for: url,
                                                        maxPixelSize: maxPixel,
                                                        aspect: aspect,
                                                        cornerRadius: radius) {
                imageView.image = hit
            } else {
                imageView.image = nil
                MediaLoader.shared.load(url: url,
                                        maxPixelSize: maxPixel,
                                        aspect: aspect,
                                        cornerRadius: radius) { [weak self] image in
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
