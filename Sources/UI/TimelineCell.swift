import UIKit

/// 时间流瓦片：单层图片 + 视频时长 / 实况角标。
///
/// 结构说明（2026-12-16 按官方口径重写，解决「外框不动、图片在框里飘」）：
///   tvOS 的焦点浮动作用在 `UIImageView` 的**内容**上，`layer.cornerRadius`
///   是图层属性、不参与浮动。之前「图层圆角 + 内容浮动」= 两层，必然错位。
///   现在只有一层：圆角在解码时烘焙进图片 alpha（见 `ImageDownsampler.rounded`），
///   再配 `masksFocusEffectToContents`（官方：焦点外观按图片 alpha 裁形），
///   于是圆角矩形就是图片本身，放大、视差、光泽一起走。
///
/// 圆角 16pt：Apple HIG 没有给照片瓦片的固定圆角数值（只规定网格尺寸/间距/安全区），
/// 这是观感取值，不是官方数值。
final class TimelineCell: UICollectionViewCell {

    static let reuseID = "TimelineCell"

    /// 圆角（pt）。
    static let cornerRadius: CGFloat = 16

    /// 解码时用的圆角（像素）。图片按 410pt×scale 解码，所以半径也要乘 scale。
    static var cornerRadiusInPixels: CGFloat { cornerRadius * ScreenMetrics.scale }

    private let placeholder = UIView()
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

        // 占位只有一层底色，和图片同圆角；图片到了就被完全盖住，
        // 只在图片透明角下露出同形状的底色，不会形成第二层边框。
        placeholder.backgroundColor = UIColor(white: 1, alpha: 0.06)
        placeholder.layer.cornerRadius = Self.cornerRadius
        placeholder.layer.cornerCurve = .continuous
        placeholder.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(placeholder)

        // 系统焦点效果的总开关：放大、视差、光泽都由它驱动。
        imageView.adjustsImageWhenAncestorFocused = true
        imageView.masksFocusEffectToContents = true
        imageView.contentMode = .scaleAspectFill
        imageView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(imageView)

        badge.font = .systemFont(ofSize: 18, weight: .medium)
        badge.textColor = .white
        badge.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        badge.layer.cornerRadius = 10
        badge.layer.cornerCurve = .continuous
        badge.clipsToBounds = true
        badge.translatesAutoresizingMaskIntoConstraints = false
        // 官方文档：overlayContentView 里的视图会获得与图片相同的浮动效果，
        // 角标放这里才不会和图片脱层。
        imageView.overlayContentView.addSubview(badge)

        NSLayoutConstraint.activate([
            placeholder.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            placeholder.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            placeholder.topAnchor.constraint(equalTo: contentView.topAnchor),
            placeholder.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            imageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            imageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            badge.trailingAnchor.constraint(equalTo: imageView.overlayContentView.trailingAnchor, constant: -12),
            badge.bottomAnchor.constraint(equalTo: imageView.overlayContentView.bottomAnchor, constant: -12)
        ])
    }

    func configure(item: MediaItem) {
        currentURL = item.thumbnailURL

        if let url = item.thumbnailURL {
            let maxPixel = ScreenMetrics.tileMaxPixel
            let radius = Self.cornerRadiusInPixels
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

    private static func formatDuration(_ sec: Int) -> String {
        guard sec > 0 else { return "0:00" }
        return String(format: "%d:%02d", sec / 60, sec % 60)
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageView.image = nil
        badge.isHidden = true
        currentURL = nil
    }
}