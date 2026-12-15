import UIKit
import ImageIO

/// 图片解码降采样。
///
/// 依据 WWDC18《iOS Memory Deep Dive》与 UIKit Fundamentals：
/// 用 `UIImage` 绘图缩放会先把整图解进内存、产生内存尖峰；
/// ImageIO 的 `CGImageSourceCreateThumbnailAtIndex` 是流式解码，
/// 只付结果图那份脏内存，且比 UIImage 缩放快约 50%。
///
/// 2026-12-16 新增「圆角烘焙进 alpha」：
/// tvOS 的焦点浮动作用在图片**内容**上，而 `layer.cornerRadius` 是图层属性、
/// 不参与浮动 —— 两者叠加就出现「外框静止、图片在框里飘」。
/// 官方对这种情况提供的工具是 `UIImageView.masksFocusEffectToContents`
/// （焦点外观按图片 alpha 裁形），所以圆角必须写进图片自身的 alpha。
enum ImageDownsampler {

    /// 按最长边上限降采样解码。`maxPixelSize` 单位是像素，不是点。
    /// - Parameters:
    ///   - aspect: 目标宽高比（宽/高）。>0 时先中心裁到该比例，保证圆角不会被
    ///     `scaleAspectFill` 二次裁掉。0 表示不裁。
    ///   - cornerRadius: 圆角半径（像素）。>0 时把圆角烘焙进 alpha。
    static func downsample(data: Data,
                           maxPixelSize: CGFloat,
                           aspect: CGFloat = 0,
                           cornerRadius: CGFloat = 0) -> UIImage? {
        guard maxPixelSize > 0 else {
            let image = UIImage(data: data)
            return finish(image, aspect: aspect, cornerRadius: cornerRadius)
        }

        // 源对象本身不缓存全图，避免解码前就把大图铺进内存。
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else {
            return nil
        }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            // 尊重 EXIF 方向，竖拍照片不会被转错。
            kCGImageSourceCreateThumbnailWithTransform: true,
            // 当场解码，别留到上屏那一刻再解。
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(maxPixelSize)
        ]

        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return finish(UIImage(cgImage: cgImage), aspect: aspect, cornerRadius: cornerRadius)
    }

    /// 先按比例中心裁切，再烘焙圆角。
    ///
    /// 为什么必须裁：瓦片是 16:9，而 m 档缩略图常见 4:3。如果只烘焙圆角不裁切，
    /// `scaleAspectFill` 会把图放大填满并裁掉上下边 —— 圆角正好在被裁掉的那部分，
    /// 屏幕上又变回方角。按目标比例裁好之后，显示端不需要再做任何裁剪。
    private static func finish(_ image: UIImage?, aspect: CGFloat, cornerRadius: CGFloat) -> UIImage? {
        guard let image else { return nil }
        let cropped = aspect > 0 ? crop(image, toAspect: aspect) : image
        guard let cropped else { return nil }
        return cornerRadius > 0 ? rounded(cropped, radius: cornerRadius) : cropped
    }

    /// 中心裁切到指定宽高比。
    private static func crop(_ image: UIImage, toAspect aspect: CGFloat) -> UIImage? {
        guard let cg = image.cgImage, aspect > 0 else { return image }
        let width = CGFloat(cg.width)
        let height = CGFloat(cg.height)
        guard width > 1, height > 1 else { return image }

        let current = width / height
        if abs(current - aspect) < 0.001 { return image }

        var rect = CGRect(x: 0, y: 0, width: width, height: height)
        if current > aspect {
            // 太宽：裁左右
            let newWidth = (height * aspect).rounded(.down)
            rect = CGRect(x: ((width - newWidth) / 2).rounded(.down), y: 0,
                          width: newWidth, height: height)
        } else {
            // 太高：裁上下
            let newHeight = (width / aspect).rounded(.down)
            rect = CGRect(x: 0, y: ((height - newHeight) / 2).rounded(.down),
                          width: width, height: newHeight)
        }
        guard let croppedCG = cg.cropping(to: rect) else { return nil }
        return UIImage(cgImage: croppedCG)
    }

    /// 把圆角裁进 alpha 通道，返回透明角的图片。
    ///
    /// 说明：`CALayer.cornerCurve = .continuous` 的连续曲线（squircle）没有公开
    /// 绘图 API，这里用圆弧近似；16pt 半径、410pt 宽的瓦片上肉眼无差异。
    static func rounded(_ image: UIImage?, radius: CGFloat) -> UIImage? {
        guard let image, radius > 0 else { return image }
        let size = image.size
        guard size.width > 1, size.height > 1 else { return image }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1            // 图片已是像素尺寸，别再乘一遍屏幕倍率
        format.opaque = false       // 必须非不透明，圆角才是真透明
        let renderer = UIGraphicsImageRenderer(size: size, format: format)

        let output = renderer.image { _ in
            let rect = CGRect(origin: .zero, size: size)
            UIBezierPath(roundedRect: rect, cornerRadius: radius).addClip()
            image.draw(in: rect)
        }
        return output.withRenderingMode(.alwaysOriginal)
    }
}