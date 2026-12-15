import Foundation

/// 二级分类网格里的一个条目（地点 / 人物 / 相册 / 智能分类 / 媒体类型）。
///
/// 点进去直接进入时间流，不设中间分级（需求 R4）。
struct CategoryItem: Identifiable, Equatable {

    enum Kind: String {
        case place, person, album, smart, mediaType
    }

    let id: String
    let kind: Kind
    let title: String
    let subtitle: String?
    let itemCount: Int
    let coverURL: URL?

    // MARK: - 各分类的定位参数

    /// 人物：服务端 personId。
    let personId: Int?
    /// 地点：国家 / 城市（bbox 分类逻辑保留，tvOS 端只负责把参数带回 Repository）。
    let country: String
    let city: String
    /// 智能分类：服务端路径与过滤体。
    let path: String
    let body: String
    /// 相册：服务端 albumId。
    let albumId: Int?

    init(id: String,
         kind: Kind,
         title: String,
         subtitle: String? = nil,
         itemCount: Int = 0,
         coverURL: URL? = nil,
         personId: Int? = nil,
         country: String = "",
         city: String = "",
         path: String = "",
         body: String = "",
         albumId: Int? = nil) {
        self.id = id
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.itemCount = itemCount
        self.coverURL = coverURL
        self.personId = personId
        self.country = country
        self.city = city
        self.path = path
        self.body = body
        self.albumId = albumId
    }

    static func == (lhs: CategoryItem, rhs: CategoryItem) -> Bool {
        lhs.id == rhs.id && lhs.kind == rhs.kind
    }
}
