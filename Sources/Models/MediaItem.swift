import Foundation

/// 时间流里的一张照片 / 一段视频。
///
/// 字段对齐 Android 版 `GalleryPhoto` + `MediaItem`，只保留 tvOS 端要用的部分：
/// 展示（缩略图、标题、地点、时间）、详情（原图/视频流、像素尺寸、旋转、时长）、角标（实况）。
struct MediaItem: Identifiable, Equatable {

    /// 服务端数字 id 的字符串形式。
    let id: String

    /// 服务端 photoUUID；拼图片流地址时需要，光有 id 拼不出缩略图。
    let photoUUID: String?

    let kind: MediaKind

    /// 上屏标题（文件名或相册名）。
    let title: String

    /// 服务端原始时间串（`yyyy:MM:dd HH:mm:ss`），可能为空。
    let dateTime: String?

    /// 分组用 day key（`yyyy-MM-dd`）。
    let dateKey: String

    /// 拍摄地点（geo 精简后），可能为空。
    let location: String?

    let fileName: String

    /// 服务端像素尺寸（未按 rotation 摆正）。
    let pixelWidth: Int
    let pixelHeight: Int

    /// 容器声明的旋转角（0/90/180/270）。
    let rotation: Int

    /// 视频时长（秒）；0 = 未知。
    let durationSec: Int

    /// 实况 / 动图（isLive > 0）。
    let isLive: Bool

    /// 缩略图流地址（m 档）。
    let thumbnailURL: URL?

    /// 原图 / 视频流地址。
    let mediaURL: URL?

    var isVideo: Bool { kind.isVideo }

    static func == (lhs: MediaItem, rhs: MediaItem) -> Bool {
        lhs.id == rhs.id
    }
}
