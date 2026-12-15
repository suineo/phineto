import UIKit

/// 时间流瓦片：圆角卡片 + 缩略图 + 视频时长 / 实况角标。
///
/// 焦点视觉改为**整块缩放**（对齐 B 站 Apple TV 客户端的观感）：
/// 系统的 `adjustsImageWhenAncestorFocused` 只放大 image view 的帧，
/// 圆角边框、角标都不跟着动，看起来像"图片在框里涨、框不动"。
/// 所以这里关掉系统效果，自己缩放整张卡（圆角、角标、阴影一起变）。
final class TimelineCell: UICollectionViewCell {

    static let reuseID = "TimelineCell"

    private let card = UIView()
    private let imageView = UIImageView()
    private let badge = UILabel()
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

        // 卡片：圆角 + 裁剪，图片和角标都放进去，缩放时一起动。
        card.layer.cornerRadius = 12
        card.layer.cornerCurve = .continuous
        card.clipsToBounds = true
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowRadius = 24
        card.layer.shadowOffset = CGSize(width: 0, height: 12)
        card.layer.shadowOpacity = 0
        card.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(card)

        imageView.adjustsImageWhenAncestorFocused = false
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(imageView)

        badge.font = .systemFont(ofSize: 18, weight: .medium)
        badge.textColor = .white
        badge.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        badge.layer.cornerRadius = 10
        badge.layer.cornerCurve = .continuous
        badge.clipsToBounds = true
        badge.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(badge)

        NSLayoutConstraint.activate([
            card.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            card.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            card.topAnchor.constraint(equalTo: contentView.topAnchor),
            card.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            imageView.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            imageView.topAnchor.constraint(equalTo: card.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: card.bottomAnchor),

            badge.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            badge.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12)
        ])
    }

    func configure(item: MediaItem) {
        currentURL = item.thumbnailURL

        let hue = abs(item.id.hashValue) % 12
        imageView.backgroundColor = UIColor(hue: CGFloat(hue) / 12.0,
                                            saturation: 0.28,
                                            brightness: 0.34,
                                            alpha: 1)

        if let url = item.thumbnailURL {
            // 按瓦片目标像素降采样解码，不把 1707px 的 m 档整张解进内存。
            let maxPixel = AppConfig.Media.tileMaxPixel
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

        if item.isVideo {
            badge.isHidden = false
            badge.text = "  \(Self.formatDuration(item.durationSec))  "
        } else if item.isLive {
            badge.isHidden = false
            badge.text = "  实况  "
        } else {
            badge.isHidden = true
        }
    }

    // MARK: - 焦点

    override func didUpdateFocus(in context: UIFocusUpdateContext,
                                 with coordinator: UIFocusAnimationCoordinator) {
        super.didUpdateFocus(in: context, with: coordinator)

        let focused = (context.nextFocusedView === self || context.nextFocusedView === contentView)
        coordinator.addCoordinatedAnimations({
            self.card.transform = focused
                ? CGAffineTransform(scaleX: 1.06, y: 1.06)
                : .identity
            self.card.layer.shadowOpacity = focused ? 0.45 : 0
        }, completion: nil)

        // 放大的瓦片要压在邻居之上，否则会被后绘制的邻居盖住一半。
        layer.zPosition = focused ? 10 : 0
    }

    private static func formatDuration(_ sec: Int) -> String {
        guard sec > 0 else { return "0:00" }
        return String(format: "%d:%02d", sec / 60, sec % 60)
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageView.image = nil
        badge.isHidden = true
        currentURL = nil
        card.transform = .identity
        card.layer.shadowOpacity = 0
        layer.zPosition = 0
    }
}