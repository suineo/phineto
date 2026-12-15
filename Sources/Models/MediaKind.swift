import Foundation

/// 媒体类型，对齐服务端 `category` 字段（`photo` / `video`）。
enum MediaKind: String, Codable {
    case photo
    case video

    var isVideo: Bool { self == .video }
}
