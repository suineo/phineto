import Foundation

/// 数据仓库：Repository 层是 UI 与网络之间的唯一中间层。
///
/// 依赖方向：UI → Repository → Network → Models / Core，单向不反向。
/// 本批先用 Mock 数据把界面与导航链路跑通；真实接口在各 TODO 处分流接入。
final class LibraryRepository {

    private let api: APIClient
    private let session: SessionStore

    init(api: APIClient, session: SessionStore = .shared) {
        self.api = api
        self.session = session
    }

    // MARK: - 时间流

    /// 取某条时间流在指定年份下的按日分组内容。
    /// - Parameters:
    ///   - scope: 流的出身（图库 / 人物 / 地点 / 分类 / 相册 / 最近）
    ///   - year: 选中年份；nil 表示当前年
    func timeline(for scope: TimelineScope,
                  year: Int?,
                  completion: @escaping (Result<[TimelineDay], Error>) -> Void) {
        // TODO: 真实接口按 scope.type 分流：
        //   .all       gallery/getList（mode=index，start_time/end_time/limit/offset）
        //   .favorite  gallery/getList 带 is_collect=1
        //   .person    ai-person/photoLibrary/list（personId）
        //   .place     search/results 带 photo_location 过滤（country/city，bbox 逻辑保留）
        //   .category  search/results 带分类过滤（path/body）
        //   .album     album/photos（albumId，offset 翻页）
        //   .recent    explore/recent_timeline 先取有内容的天，再按天 getList
        // 时间参数格式 yyyy:MM:dd HH:mm:ss（冒号分隔，不是短横线）。
        completion(.success(Self.makeMockTimeline(year: year)))
    }

    // MARK: - 二级分类

    /// 取某个侧栏入口下的二级分类条目。点进去直接进时间流（R4）。
    func categories(for action: String,
                    completion: @escaping (Result<[CategoryItem], Error>) -> Void) {
        // TODO: 真实接口：
        //   places      explore/geos
        //   people      ai-person/list
        //   albums      album/list
        //   smart       media_category/list 或 ai-smart-rec/categories
        //   media_types media_category/list
        completion(.success(Self.makeMockCategories(action: action)))
    }
}

// MARK: - Mock 数据（本批占位，接真实接口后删除）

private extension LibraryRepository {

    static func makeMockTimeline(year: Int?) -> [TimelineDay] {
        let calendar = Calendar(identifier: .gregorian)
        let now = Date()
        let targetYear = year ?? calendar.component(.year, from: now)

        let locations = ["大连市", "沈阳市", "北京市", "上海市", ""]
        var days: [TimelineDay] = []
        var itemSeq = 0

        for dayOffset in (0..<60).reversed() {
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: now) else { continue }
            let comp = calendar.dateComponents([.year], from: date)
            guard comp.year == targetYear else { continue }

            var items: [MediaItem] = []
            let count = 2 + Int.random(in: 0...2)
            for _ in 0..<count {
                itemSeq += 1
                let isVideo = Int.random(in: 0...4) == 0
                let loc = locations.randomElement() ?? ""
                let dateStr = NASDateFormatter.server.string(from: date)
                let dateKey = NASDateFormatter.dayKey(from: date)
                let fileName = isVideo ? "video_\(itemSeq).mp4" : "IMG_\(itemSeq).jpg"

                items.append(MediaItem(
                    id: "\(itemSeq)",
                    photoUUID: nil,
                    kind: isVideo ? .video : .photo,
                    title: fileName,
                    dateTime: dateStr,
                    dateKey: dateKey,
                    location: loc,
                    fileName: fileName,
                    pixelWidth: 1080,
                    pixelHeight: 1920,
                    rotation: 0,
                    durationSec: isVideo ? 15 : 0,
                    isLive: false,
                    thumbnailURL: nil,
                    mediaURL: nil))
            }

            if !items.isEmpty {
                days.append(TimelineDay(
                    id: dateKey,
                    title: NASDateFormatter.displayDate(date),
                    subtitle: "\(items.count) 项",
                    items: items))
            }
        }
        return days
    }

    static func makeMockCategories(action: String) -> [CategoryItem] {
        switch action {
        case "places":
            return [
                CategoryItem(id: "place-dl", kind: .place, title: "大连市", subtitle: "1,204 项",
                             itemCount: 1204, country: "中国", city: "大连市"),
                CategoryItem(id: "place-sy", kind: .place, title: "沈阳市", subtitle: "318 项",
                             itemCount: 318, country: "中国", city: "沈阳市"),
                CategoryItem(id: "place-bj", kind: .place, title: "北京市", subtitle: "256 项",
                             itemCount: 256, country: "中国", city: "北京市"),
                CategoryItem(id: "place-sh", kind: .place, title: "上海市", subtitle: "142 项",
                             itemCount: 142, country: "中国", city: "上海市")
            ]
        case "people":
            return [
                CategoryItem(id: "p-1", kind: .person, title: "人物 1", subtitle: "486 项",
                             itemCount: 486, personId: 1),
                CategoryItem(id: "p-2", kind: .person, title: "人物 2", subtitle: "203 项",
                             itemCount: 203, personId: 2),
                CategoryItem(id: "p-3", kind: .person, title: "人物 3", subtitle: "97 项",
                             itemCount: 97, personId: 3)
            ]
        case "albums":
            return [
                CategoryItem(id: "a-1", kind: .album, title: "家庭相册", subtitle: "512 项",
                             itemCount: 512, albumId: 1),
                CategoryItem(id: "a-2", kind: .album, title: "旅行记录", subtitle: "188 项",
                             itemCount: 188, albumId: 2)
            ]
        case "smart":
            return [
                CategoryItem(id: "s-1", kind: .smart, title: "实况照片", subtitle: "64 项",
                             itemCount: 64, path: "live", body: ""),
                CategoryItem(id: "s-2", kind: .smart, title: "收藏", subtitle: "120 项",
                             itemCount: 120, path: "favorite", body: "")
            ]
        case "media_types":
            return [
                CategoryItem(id: "m-photo", kind: .mediaType, title: "照片", subtitle: "32,039 项",
                             itemCount: 32039, path: "photo", body: ""),
                CategoryItem(id: "m-video", kind: .mediaType, title: "视频", subtitle: "1,854 项",
                             itemCount: 1854, path: "video", body: "")
            ]
        default:
            return []
        }
    }
}
