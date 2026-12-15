import UIKit
import ImageIO

/// 图片解码降采样。
///
/// 依据 WWDC18《iOS Memory Deep Dive》与 UIKit Fundamentals：
/// 用 `UIImage` 绘图缩放会先把整图解码进内存、产生内存尖峰；
/// ImageIO 的 `CGImageSourceCreateThumbnailAtIndex` 是流式解码，
/// 只付结果图那份脏内存，且比 UIImage 缩放快约 50%。
enum ImageDownsampler {

    /// 按最长边上限降采样解码。`maxPixelSize` 单位是像素，不是点。
    static func downsample(data: Data, maxPixelSize: CGFloat) -> UIImage? {
        guard maxPixelSize > 0 else { return UIImage(data: data) }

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
        return UIImage(cgImage: cgImage)
    }
}