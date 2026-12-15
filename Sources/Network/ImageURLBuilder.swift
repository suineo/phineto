import Foundation

/// 媒体流地址拼装。
///
/// 实测（2026-12-15）：
///   图片流  /p/api/v1/stream/p/t/{id}/{tier}/{uuid}
///   视频流  /p/api/v1/stream/v/{id}
/// 图片流只带 accesstoken 即可，不需要 authx；视频是 mp4，AVPlayer 可原生播放可 seek。
enum ImageURLBuilder {

    static var baseURL: URL? {
        if let nas = SessionStore.shared.nasURL, !nas.isEmpty {
            return NASAddress.httpBaseURL(from: nas)
        }
        return URL(string: AppConfig.baseURLString)
    }

    /// 图片缩略图 / 原图地址。uuid 缺失时返回 nil，由加载器给占位。
    static func photoStream(id: String, uuid: String?, tier: AppConfig.ImageTier) -> URL? {
        guard let uuid, !uuid.isEmpty else { return nil }
        let path = Endpoints.photoStream
            .replacingOccurrences(of: "{id}", with: id)
            .replacingOccurrences(of: "{tier}", with: tier.rawValue)
            .replacingOccurrences(of: "{uuid}", with: uuid)
        return baseURL?.appendingPathComponent(path)
    }

    /// 视频流地址。
    static func videoStream(id: String) -> URL? {
        let path = Endpoints.videoStream.replacingOccurrences(of: "{id}", with: id)
        return baseURL?.appendingPathComponent(path)
    }
}
