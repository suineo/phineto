import UIKit

/// 时间流瓦片：缩略图 + 视频时长 / 实况角标。
///
/// 焦点态先沿用 tvOS 系统默认（聚焦放大 + 系统光晕）；
/// 系统光晕是否需要抑制，放到真机批次再定（见文档待验证项）。
final class TimelineCell: UICollectionViewCell {

    static let reuseID = "TimelineCell"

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
        // tvOS 焦点视觉的唯一开关：不打开这个属性，系统不会给任何放大/光照/视差。
        // 官方文档：默认 false；置 true 后祖先获得焦点时按 focusedFrameGuide 调整图像帧，
        // 受支持的 Apple TV 上以 Liquid Glass 效果渲染。
        imageView.adjustsImageWhenAncestorFocused = true
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(imageView)

        // 焦点放大要能溢出 cell 边界，否则视觉被裁掉一半。
        contentView.clipsToBounds = false
        clipsToBounds = false

        badge.font = .systemFont(ofSize: 18, weight: .medium)
        badge.textColor = .white
        badge.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        badge.layer.cornerRadius = 10
        badge.layer.cornerCurve = .continuous
        badge.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(badge)

        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            imageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            badge.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            badge.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12)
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
            badge.text = " \(Self.formatDuration(item.durationSec)) "
        } else if item.isLive {
            badge.isHidden = false
            badge.text = " 实况 "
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
