import UIKit

/// 时间流瓦片：圆角矩形 + 缩略图 + 视频时长 / 实况角标。
///
/// 焦点视觉**交回系统**（这是上一版的错误修正）：
///   - 自己写 `transform = 1.06` 虽然能让"框"跟着放大，但同时把系统焦点效果
///     （视差晃动、玻璃高光、Liquid Glass 光泽）全丢了 —— 遥控器触摸板怎么晃都不动。
///   - 改成 `adjustsImageWhenAncestorFocused = true` 后，系统负责放大 + 视差 + 高光；
///     瓦片本身就是这张图（没有额外的"框"），所以视觉上仍然是整块在放大。
///   - `masksFocusEffectToContents = true` 让高光被圆角裁住，不会溢出成方块。
///
/// 圆角取 16pt（continuous）。Apple HIG 没有给照片瓦片的固定圆角数值，
/// 只规定网格尺寸/间距/安全区；参考 Apple TV app 与 B 站客户端的观感取 16pt。
final class TimelineCell: UICollectionViewCell {

    static let reuseID = "TimelineCell"

    static let cornerRadius: CGFloat = 16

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

        // 系统焦点效果的总开关：放大、视差、光泽都由它驱动。
        imageView.adjustsImageWhenAncestorFocused = true
        imageView.masksFocusEffectToContents = true
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = Self.cornerRadius
        imageView.layer.cornerCurve = .continuous
        imageView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(imageView)

        badge.font = .systemFont(ofSize: 18, weight: .medium)
        badge.textColor = .white
        badge.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        badge.layer.cornerRadius = 10
        badge.layer.cornerCurve = .continuous
        badge.clipsToBounds = true
        badge.translatesAutoresizingMaskIntoConstraints = false
        // 官方文档：overlayContentView 会跟随 imageView 一起获得浮动/视差效果，
        // 角标放这里才会跟着一起动（放 contentView 里会脱层）。
        imageView.overlayContentView.addSubview(badge)

        NSLayoutConstraint.activate([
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

        let hue = abs(item.id.hashValue) % 12
        imageView.backgroundColor = UIColor(hue: CGFloat(hue) / 12.0,
                                            saturation: 0.28,
                                            brightness: 0.34,
                                            alpha: 1)

        if let url = item.thumbnailURL {
            // 按瓦片目标像素降采样解码，不把 1707px 的 m 档整张解进内存。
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