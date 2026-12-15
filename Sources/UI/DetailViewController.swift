import UIKit

/// 大图详情页。
///
/// 需求 R5：左下角长期显示日期 + 地点，可调出小菜单；R7：无退出程序面板。
/// 视频播放器（AVPlayer）放到后续批次；本批详情图先走图片流。
///
/// 2026-12-16 针对「原图要等 5 秒」：
///   ① o 档请求走 `MediaLoader.Priority.detail`（独立 URLSession，不排在缩略图队列后）；
///   ② L2 磁盘按 URL 单键，同一份字节不再重复下载；
///   ③ 打开瞬间先用瓦片尺寸的位图占位（磁盘命中、几十毫秒），再换 m、再换 o；
///   ④ 右上角 NetworkHUD 把这次 o 档的字节数/耗时/解码耗时打在屏幕上，
///      用来判断是「文件太大」还是「服务端现生成」。
final class DetailViewController: UIViewController {

    private let item: MediaItem

    private let imageView = UIImageView()
    private let metaLabel = UILabel()
    private let locationLabel = UILabel()
    private let menuButton = UIButton(type: .system)
    private var networkHUD: NetworkHUD?

    init(item: MediaItem) {
        self.item = item
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        MediaLoader.shared.onMetrics = nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupImage()
        setupOverlay()
        networkHUD = NetworkHUD.attachIfEnabled(to: view)
        MediaLoader.shared.onMetrics = { [weak self] metrics in
            self?.networkHUD?.show(metrics)
        }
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
        // 三段式，任何一段到了就换，不等后一段：
        //   ① 瓦片尺寸位图（磁盘里已有字节，解码几十毫秒）—— 立刻有内容
        //   ② m 档按屏幕像素解码（同一份字节的另一次解码，不额外下载）
        //   ③ o 档原图（局域网内唯一高画质来源）
        if let thumb = item.thumbnailURL {
            MediaLoader.shared.load(url: thumb,
                                    maxPixelSize: ScreenMetrics.tileMaxPixel,
                                    priority: .detail) { [weak self] image in
                guard let self, self.imageView.image == nil, let image else { return }
                self.imageView.image = image
            }
            MediaLoader.shared.load(url: thumb,
                                    maxPixelSize: ScreenMetrics.detailMaxPixel,
                                    priority: .detail) { [weak self] image in
                guard let self, let image else { return }
                if (self.imageView.image?.size.width ?? 0) < image.size.width {
                    self.imageView.image = image
                }
            }
        }

        guard let original = item.mediaURL else { return }
        MediaLoader.shared.load(url: original,
                                maxPixelSize: ScreenMetrics.detailMaxPixel,
                                priority: .detail) { [weak self] image in
            guard let self, let image else { return }
            self.imageView.image = image
            self.networkHUD?.showImageSize(image.size, viewSize: self.view.bounds.size)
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