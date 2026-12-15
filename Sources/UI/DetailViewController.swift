import UIKit

/// 大图详情页。
///
/// 需求 R5：左下角长期显示日期 + 地点，可调出小菜单；R7：无退出程序面板。
/// 视频播放器（AVPlayer）放到后续批次；本批详情图先走图片流。
final class DetailViewController: UIViewController {

    private let item: MediaItem

    private let imageView = UIImageView()
    private let metaLabel = UILabel()
    private let locationLabel = UILabel()
    private let menuButton = UIButton(type: .system)

    init(item: MediaItem) {
        self.item = item
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupImage()
        setupOverlay()
        loadImage()
    }

    private func setupImage() {
        imageView.contentMode = .scaleAspectFit
        imageView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(imageView)
        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            imageView.topAnchor.constraint(equalTo: view.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func setupOverlay() {
        metaLabel.font = .systemFont(ofSize: 26, weight: .medium)
        metaLabel.textColor = .white
        metaLabel.shadowColor = .black
        metaLabel.shadowOffset = CGSize(width: 0, height: 1)

        locationLabel.font = .systemFont(ofSize: 22, weight: .regular)
        locationLabel.textColor = .white.withAlphaComponent(0.85)
        locationLabel.shadowColor = .black

        metaLabel.translatesAutoresizingMaskIntoConstraints = false
        locationLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(metaLabel)
        view.addSubview(locationLabel)

        if let date = NASDateFormatter.date(fromServerString: item.dateTime) {
            metaLabel.text = NASDateFormatter.detailLine(date)
        } else {
            metaLabel.text = item.fileName
        }
        locationLabel.text = item.location ?? ""
        locationLabel.isHidden = (item.location ?? "").isEmpty

        var cfg = UIButton.Configuration.plain()
        cfg.title = "更多"
        cfg.image = UIImage(systemName: "ellipsis.circle")
        menuButton.configuration = cfg
        menuButton.translatesAutoresizingMaskIntoConstraints = false
        menuButton.addTarget(self, action: #selector(openMenu), for: .primaryActionTriggered)
        view.addSubview(menuButton)

        NSLayoutConstraint.activate([
            metaLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 90),
            metaLabel.bottomAnchor.constraint(equalTo: locationLabel.topAnchor, constant: -6),
            locationLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 90),
            locationLabel.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -60),

            menuButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -90),
            menuButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -60)
        ])
    }

    private func loadImage() {
        // 三段式，越靠后越清晰，任何一段到了就换，不等后一段：
        //   ① 瓦片缩略图（大概率已在内存，进大图第一帧就有内容）
        //   ② m 档 1707px（约 117KB，局域网几十毫秒）
        //   ③ o 档原图（画质来源），按屏幕像素 1920 解码
        // 之前慢的根因有三条：o 档解码到 3840（像素翻 4 倍）、没有磁盘缓存（每次重下）、
        // 没有预取（打开瞬间才开始下载）。三条都在这版处理掉了。
        if let thumb = item.thumbnailURL {
            MediaLoader.shared.load(url: thumb,
                                    maxPixelSize: AppConfig.Media.tileMaxPixel) { [weak self] image in
                guard let self, self.imageView.image == nil, let image else { return }
                self.imageView.image = image
            }
        }

        if let medium = item.thumbnailURL {
            MediaLoader.shared.load(url: medium,
                                    maxPixelSize: AppConfig.Media.detailMaxPixel) { [weak self] image in
                guard let self, let image else { return }
                // m 档到了就换掉模糊的瓦片图；之后 o 档到了再覆盖一次。
                if self.imageView.image?.size.width ?? 0 < image.size.width {
                    self.imageView.image = image
                }
            }
        }

        guard let original = item.mediaURL else { return }
        MediaLoader.shared.load(url: original,
                                maxPixelSize: AppConfig.Media.detailMaxPixel) { [weak self] image in
            guard let self, let image else { return }
            self.imageView.image = image
        }
    }

    @objc private func openMenu() {
        // 小菜单（收藏 / 详细信息 / 实况短片等）下一批接入；本批轻提示占位。
        ToastHUD.show("详情菜单待接入")
    }

    /// Menu 键 = 返回上一屏（tvOS 规范）。在此消费，避免事件冒泡到系统退到主页。
    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if presses.contains(where: { $0.type == .menu }) {
            dismiss(animated: true)
            return
        }
        super.pressesBegan(presses, with: event)
    }
}
