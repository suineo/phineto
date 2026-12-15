import UIKit

/// 屏幕像素尺度：解码尺寸的唯一来源。
///
/// 官方依据（Apple Developer Tech Talk《Updating Your App for Apple TV 4K》）：
///   "When attached to a 4K television, UIKit will now automatically select retina assets.
///    You can inspect what screen scale the device is running in by inspecting the scale
///    property of the main UIScreen. You can also determine the pixel resolution of the
///    attached display by using the nativeBounds property."
/// 即：Apple TV 4K 上 `UIScreen.main.scale == 2`，逻辑画布仍是 1920×1080 pt，
/// 但**渲染像素是 3840×2160**。所以图片要按 pt×scale 解，按 pt 解会在 4K 面板上发虚。
///
/// 之前有一版把详情解码改成 1920（把 pt 当 px），属于误判，已按此纠正。
enum ScreenMetrics {

    /// 4K 电视 = 2，HD 电视 = 1。
    static var scale: CGFloat { UIScreen.main.scale }

    /// 逻辑画布尺寸（pt）。tvOS 恒为 1920×1080。
    static var bounds: CGSize { UIScreen.main.bounds.size }

    /// 物理像素尺寸（px）。4K 电视上为 3840×2160。
    static var nativeSize: CGSize {
        UIScreen.main.nativeBounds.size == .zero
            ? CGSize(width: bounds.width * scale, height: bounds.height * scale)
            : UIScreen.main.nativeBounds.size
    }

    /// 瓦片解码上限：瓦片 410pt 宽，乘以屏幕倍率（4K 上 820px）。
    static var tileMaxPixel: CGFloat { 410 * scale }

    /// 详情解码上限：全屏最长边，乘以屏幕倍率（4K 上 3840px）。
    /// 这就是"原图档 + 屏幕原生像素"，既不发虚也不多解。
    static var detailMaxPixel: CGFloat { max(bounds.width, bounds.height) * scale }
}