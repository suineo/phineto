import Foundation

/// 一条时间流的「出身」。
///
/// 对齐 Android 版 `TimelineScope`：首页图库与各分类复用同一个渲染器，
/// 差别只在数据从哪来、胶囊写什么。二级分类点进来直接是时间流（R4）。
struct TimelineScope: Equatable {

    enum ScopeType: String {
        case all, favorite, person, place, category, album, recent
    }

    var type: ScopeType
    /// 一级名（胶囊左段）：图库 / 收藏 / 人物 / 地点 / 智能分类。
    var title1: String
    /// 二级名（胶囊右段）：具体人物名、城市名、分类名，可空。
    var title2: String?
    /// 这条流在侧栏里对应哪个 action（用于侧栏高亮定位）。
    var menuAction: String

    // PERSON
    var personId: Int?
    // PLACE
    var country: String
    var city: String
    // CATEGORY
    var path: String
    var body: String
    // ALBUM
    var albumId: Int?

    private init(type: ScopeType,
                 title1: String,
                 title2: String? = nil,
                 menuAction: String,
                 personId: Int? = nil,
                 country: String = "",
                 city: String = "",
                 path: String = "",
                 body: String = "",
                 albumId: Int? = nil) {
        self.type = type
        self.title1 = title1
        self.title2 = title2
        self.menuAction = menuAction
        self.personId = personId
        self.country = country
        self.city = city
        self.path = path
        self.body = body
        self.albumId = albumId
    }

    static func all() -> TimelineScope {
        .init(type: .all, title1: "图库", menuAction: "gallery")
    }

    static func favorite() -> TimelineScope {
        .init(type: .favorite, title1: "收藏", menuAction: "favorites")
    }

    static func recent() -> TimelineScope {
        .init(type: .recent, title1: "最近添加", menuAction: "recent")
    }

    static func person(id: Int, name: String) -> TimelineScope {
        .init(type: .person, title1: "人物", title2: name,
              menuAction: "people", personId: id)
    }

    static func place(country: String, city: String) -> TimelineScope {
        let name = city.isEmpty ? country : city
        return .init(type: .place, title1: "地点", title2: name,
                     menuAction: "places", country: country, city: city)
    }

    static func category(title: String, path: String, body: String,
                         menuAction: String = "smart") -> TimelineScope {
        .init(type: .category, title1: "智能分类", title2: title,
              menuAction: menuAction, path: path, body: body)
    }

    static func album(id: Int, name: String) -> TimelineScope {
        .init(type: .album, title1: "相册", title2: name,
              menuAction: "albums", albumId: id)
    }

    /// 胶囊文字：`地点 · 大连市`；二级为空时只写一级。
    var label: String {
        guard let title2, !title2.isEmpty else { return title1 }
        return "\(title1) · \(title2)"
    }

    static func == (lhs: TimelineScope, rhs: TimelineScope) -> Bool {
        lhs.type == rhs.type &&
        lhs.menuAction == rhs.menuAction &&
        lhs.personId == rhs.personId &&
        lhs.albumId == rhs.albumId &&
        lhs.country == rhs.country &&
        lhs.city == rhs.city &&
        lhs.path == rhs.path
    }
}
