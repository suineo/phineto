import UIKit

/// 网络实测叠层（调试用）。
///
/// 存在理由：用户反馈「原图要等 5 秒」，而带宽实测是 40MB/s、内网往返 2ms，
/// 光靠推理分不清是「文件太大」「服务端现生成」还是「请求走错地址」。
/// 这里把一次详情请求的**主机、状态码、字节数、传输耗时、解码耗时**直接打在屏幕上，
/// 一张截图就能定论，不用再猜。
///
/// 由 `AppConfig.Debug.networkHUD` 控制显隐，正式版关掉即可。
final class NetworkHUD: UIView {

    private let label = UILabel()
    private var metricsLine = ""
    private var sizeLine = ""

    static func attachIfEnabled(to view: UIView) -> NetworkHUD? {
        guard AppConfig.Debug.networkHUD else { return nil }
        let hud = NetworkHUD()
        hud.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hud)
        NSLayoutConstraint.activate([
            hud.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -40),
            hud.topAnchor.constraint(equalTo: view.topAnchor, constant: 40)
        ])
        return hud
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor.black.withAlphaComponent(0.65)
        layer.cornerRadius = 8
        layer.cornerCurve = .continuous

        label.font = .monospacedSystemFont(ofSize: 16, weight: .regular)
        label.textColor = UIColor(white: 0.92, alpha: 1)
        label.numberOfLines = 3
        label.text = "等待详情请求…"
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            label.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show(_ metrics: ImageFetchMetrics) {
        metricsLine = metrics.summary
        refresh()
    }

    /// 详情页专用：把「图片像素」和「视图尺寸」并排打出来。
    /// 用来判断图是没 fit、还是视图本身比屏幕大（上一版只凭肉眼猜，没法定论）。
    func showImageSize(_ imageSize: CGSize, viewSize: CGSize) {
        sizeLine = String(format: "图片 %.0f×%.0f · 视图 %.0f×%.0f",
                          imageSize.width, imageSize.height,
                          viewSize.width, viewSize.height)
        refresh()
    }

    private func refresh() {
        label.text = [metricsLine, sizeLine].filter { !$0.isEmpty }.joined(separator: "\n")
    }
}