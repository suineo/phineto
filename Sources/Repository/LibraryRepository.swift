import Foundation

/// 时间流的一页数据（分页游标 + 按日分组结果）。
struct TimelinePage {
    let days: [TimelineDay]
    let hasNext: Bool
    let nextOffset: Int
}

/// 数据仓库：Repository 层是 UI 与网络之间的唯一中间层。
///
/// 依赖方向：UI → Repository → Network → Models / Core，单向不反向。
/// 本批已接通图库（`.all`）真实分页；人物 / 地点 / 分类 / 相册 / 最近
/// 仍走 Mock 兜底，按 scope.type 在各 TODO 处分流。
final class LibraryRepository {

    private let api: APIClient
    private let session: SessionStore

    init(api: APIClient, session: SessionStore = .shared) {
        self.api = api
        self.session = session
    }

    // MARK: - 时间流（分页）

    /// 取某条时间流某一年的一页数据。
    ///
    /// 分页是刚需：单页 limit=35 会在 11 月底就断流（2026-12-15 真机实测），
    /// 必须靠 offset 连续拉取，跨页的同一天由上层合并。
    func timelinePage(for scope: TimelineScope,
                      year: Int,
                      offset: Int,
                      limit: Int,
                      completion: @escaping (Result<TimelinePage, Error>) -> Void) {
        // 本批只接通图库全量流；其余 scope 仍 Mock：
        //   .favorite  gallery/getList 带 is_collect=1
        //   .person   ai-person/photoLibrary/list（personId）
        //   .place    search/results 带 photo_location 过滤（country/city，bbox 逻辑保留）
        //   .category search/results 带分类过滤（path/body）
        //   .album    album/photos（albumId，offset 翻页）
        //   .recent   explore/recent_timeline 先取有内容的天，再按天 getList
        guard scope.type == .all else {
            let mock = offset == 0 ? Self.makeMockTimeline(year: year) : []
            completion(.success(TimelinePage(days: mock, hasNext: false, nextOffset: offset)))
            return
        }

        // 时间参数格式 yyyy:MM:dd HH:mm:ss（冒号分隔，不是短横线）。
        let query: [String: String] = [
            "start_time": "\(year):01:01 00:00:00",
            "end_time": "\(year):12:31 23:59:59",
            "limit": "\(limit)",
            "offset": "\(offset)",
            "mode": "index"
        ]

        api.get(path: Endpoints.galleryGetList, query: query) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let data):
                do {
                    let resp = try JSONDecoder().decode(GalleryListResponseDTO.self, from: data)
                    let photos = resp.data?.list ?? []
                    let items = photos.map { $0.toMediaItem(baseURL: self.api.baseURL) }
                    // 服务端给了 hasNext 就用它；没给则按「本页没满」判断到底。
                    let hasNext = resp.data?.hasNext ?? (photos.count >= limit)
                    completion(.success(TimelinePage(
                        days: self.groupByDay(items: items),
                        hasNext: hasNext && !photos.isEmpty,
                        nextOffset: offset + photos.count)))
                } catch {
                    completion(.failure(error))
                }
            case .failure(let err):
                completion(.failure(err))
            }
        }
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

    // MARK: - 分组

    /// 按日期分组，保持服务端返回顺序。
    private func groupByDay(items: [MediaItem]) -> [TimelineDay] {
        var order: [String] = []
        var map: [String: [MediaItem]] = [:]
        for item in items {
            if map[item.dateKey] == nil { order.append(item.dateKey) }
            map[item.dateKey, default: []].append(item)
        }
        return order.compactMap { key in
            guard let group = map[key], !group.isEmpty else { return nil }
            let date = NASDateFormatter.date(fromServerString: group.first?.dateTime)
            return TimelineDay(
                id: key,
                title: date.map { NASDateFormatter.displayDate($0) } ?? key,
                subtitle: "\(group.count) 项",
                items: group)
        }
    }
}

// MARK: - Mock 数据（其余 scope 兜底，接真实接口后删除）

private extension LibraryRepository {

    static func makeMockTimeline(year: Int) -> [TimelineDay] {
        let calendar = Calendar(identifier: .gregorian)
        let now = Date()

        let locations = ["大连市", "沈阳市", "北京市", "上海市", ""]
        var days: [TimelineDay] = []
        var itemSeq = 0

        for dayOffset in (0..<60).reversed() {
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: now) else { continue }
            let comp = calendar.dateComponents([.year], from: date)
            guard comp.year == year else { continue }

            var items: [MediaItem] = []
            let dateStr = NASDateFormatter.server.string(from: date)
            let dateKey = NASDateFormatter.dayKey(from: date)
            let count = 2 + Int.random(in: 0...2)
            for _ in 0..<count {
                itemSeq += 1
                let isVideo = Int.random(in: 0...4) == 0
                let loc = locations.randomElement() ?? ""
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