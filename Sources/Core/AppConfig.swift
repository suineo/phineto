import Foundation

/// Phineto 全局常量与几何参数的唯一来源。
///
/// 几何数字对照 tvOS HIG Layout（2026-12-15 核对）：
///   - 4 列瓦片宽 410pt，水平间距 40pt，最小垂直间距 100pt
///   - 各列数合计均为 1760pt = 1920 - 80*2，即左右边距 80pt
///   - 安全区上下 60pt
/// 本文件不做任何 UI 绘制，只放数值与路径。
enum AppConfig {

    // MARK: - 服务端

    /// 兜底地址。实际连接地址由登录页输入 / 已存会话决定（本地局域网直连）。
    /// 本应用只做本地连接飞牛 NAS，不考虑远程场景。
    static let baseURLString = "https://suineo.fnos.net"

    /// 图片流档位枚举（xxs / xs / s / m / o），与网页端 JS 确认的枚举一致。
    /// 列表默认 m 档；详情页可升 o 档（原图内嵌 ICC）。
    enum ImageTier: String {
        case xxs, xs, s, m, o
    }

    /// 调试开关。geometryHUD 打开时，图库左上角叠加实时几何读数，
    /// 用于用一张截图确认版式是否归位（不再靠猜）。
    enum Debug {
        static let geometryHUD = false
    }

    // MARK: - 媒体解码

    /// 解码像素上限（ImageIO 降采样目标）。
    /// tvOS 逻辑坐标 1920×1080，面板是 4K：瓦片按 2 倍像素解，详情按 4K 给足。
    enum Media {
        /// 瓦片：410pt 宽按 2 倍像素解，画质够、内存省。
        static let tileMaxPixel: CGFloat = 820
        /// 详情大图解码上限。**按屏幕逻辑像素解，不按 4K 解**：
        /// tvOS 的 UIKit 画布恒为 1920×1080（scale=1.0），4K 输出由系统上采样；
        /// 解到 3840 只是把像素数翻 4 倍、解码耗时翻倍，屏幕上一点看不出区别。
        /// 画质来源仍然是 o 档原图（色彩、细节不被压缩），只是不多解用不上的像素。
        static let detailMaxPixel: CGFloat = 1920
    }

    // MARK: - 时间流网格（HIG 四列）

    enum Grid {
        static let columns: Int = 4
        static let tileWidth: CGFloat = 410
        static let tileHeight: CGFloat = 231 // 16:9，410 * 9/16 ≈ 230.6
        static let horizontalSpacing: CGFloat = 40
        /// 同一天内相邻瓦片的垂直间距。
        static let verticalSpacing: CGFloat = 40
        /// 两个日期分组之间的间距（HIG 标题行要求的最小 100pt）。
        static let dayGroupSpacing: CGFloat = 100
        static let sideInset: CGFloat = 80
        static let topInset: CGFloat = 60
        static let bottomInset: CGFloat = 80
    }

    // MARK: - 侧栏

    enum Sidebar {
        static let width: CGFloat = 380
        static let rowHeight: CGFloat = 80
        static let topInset: CGFloat = 90
        static let bottomInset: CGFloat = 60
    }

    // MARK: - 年份胶囊

    /// HIG：segmented control 最多 7 段。这里固定「最近 5 年 + 更早」= 6 段。
    static let yearSegmentCount: Int = 6
}
