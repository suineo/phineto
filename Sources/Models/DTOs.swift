import Foundation

// MARK: - 响应包装

/// `{code, msg, data:{count,total,hasNext,list}}`，对齐 Android `GalleryListResponse`。
struct GalleryListResponseDTO: Codable {
    let code: Int?
    let msg: String?
    let data: GalleryListDataDTO?
}

struct GalleryListDataDTO: Codable {
    let count: Int?
    let total: Int?
    let hasNext: Bool?
    let list: [GalleryPhotoDTO]?
}

// MARK: - 单条媒体

/// 对齐 Android `GalleryPhoto`，只保留 tvOS 端要用的字段。
struct GalleryPhotoDTO: Codable {
    let id: Int
    let dateTime: String?
    let photoDateTime: String?
    let fileType: String?
    let category: String?
    let fileName: String?
    let width: Int?
    let height: Int?
    let rotation: Int?
    let geo: String?
    let isLive: Int?
    let mediaDuration: Int?
    let duration: String?
    let videoDuration: String?
    let photoUUID: String?
    let additional: AdditionalDTO?

    struct AdditionalDTO: Codable {
        let thumbnail: ThumbnailDTO?
    }

    struct ThumbnailDTO: Codable {
        let mUrl: String?
        let sUrl: String?
        let videoUrl: String?
        let originalUrl: String?
    }

    enum CodingKeys: String, CodingKey {
        case id, dateTime, photoDateTime, fileType, category, fileName
        case width, height, rotation, geo, isLive, mediaDuration, duration, videoDuration
        case photoUUID, additional
    }
}

// MARK: - 映射到 MediaItem

extension GalleryPhotoDTO {

    /// geo 精简：`中国,辽宁省,大连市,甘井子区,竹涛街,xxx小区` → `大连市 · xxx小区`。
    /// 对齐 Android `PhotoFmt.location`：取以"市"结尾的段当城市，最后一段当地点。
    static func location(geo: String?) -> String? {
        guard let geo, !geo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let parts = geo.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        var city: String?
        for part in parts where part.hasSuffix("市") { city = part }
        let poi = parts.last
        if let city, let poi, !city.isEmpty, !city.elementsEqual(poi) {
            return "\(city) · \(poi)"
        }
        return city ?? poi
    }

    /// 视频时长（秒）：优先 mediaDuration，其次 duration / videoDuration 数字串。
    static func duration(photo: GalleryPhotoDTO) -> Int {
        if let md = photo.mediaDuration, md > 0 { return md }
        if let d = Int(photo.duration ?? ""), d > 0 { return d }
        if let d = Int(photo.videoDuration ?? ""), d > 0 { return d }
        return 0
    }

    func toMediaItem(baseURL: URL) -> MediaItem {
        let kind: MediaKind = (category == "video") ? .video : .photo

        // 地址一律归一到会话里的局域网主机（服务端可能给绝对公网 URL，
        // 那样缩略图走内网、原图走公网，就是"原图 5 秒"的来源之一）。
        let thumbRel = additional?.thumbnail?.mUrl ?? additional?.thumbnail?.sUrl
        let thumbURL = MediaURLResolver.resolve(thumbRel, base: baseURL)

        let origRel = additional?.thumbnail?.originalUrl
        var mediaURL = MediaURLResolver.resolve(origRel, base: baseURL)
        // 需求 R5.1：originalUrl 缺失时，用 id + photoUUID 自己拼 o 档原图路径，
        // 不允许详情页退化成 m 档缩略图。只有 uuid 也没有时才留空。
        if mediaURL == nil, let uuid = photoUUID, !uuid.isEmpty {
            let path = Endpoints.photoStream
                .replacingOccurrences(of: "{id}", with: String(id))
                .replacingOccurrences(of: "{tier}", with: AppConfig.ImageTier.o.rawValue)
                .replacingOccurrences(of: "{uuid}", with: uuid)
            mediaURL = MediaURLResolver.resolve(path, base: baseURL)
        }

        let rawTime = dateTime ?? photoDateTime
        let date = NASDateFormatter.date(fromServerString: rawTime)
        let dateKey = date.map { NASDateFormatter.dayKey(from: $0) } ?? ""

        return MediaItem(
            id: String(id),
            photoUUID: photoUUID,
            kind: kind,
            title: fileName ?? "",
            dateTime: rawTime,
            dateKey: dateKey,
            location: Self.location(geo: geo),
            fileName: fileName ?? "",
            pixelWidth: width ?? 0,
            pixelHeight: height ?? 0,
            rotation: rotation ?? 0,
            durationSec: Self.duration(photo: self),
            isLive: (isLive ?? 0) > 0,
            thumbnailURL: thumbURL,
            mediaURL: mediaURL)
    }
}
