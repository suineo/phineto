import Foundation

/// NAS 接口路径集中一处，对齐 Android 版 `ApiPaths`。
/// 本批只列 tvOS 端会用到的；其余随功能补齐。
enum Endpoints {

    // 图库 / 时间流
    static let galleryGetList = "/p/api/v1/gallery/getList"
    static let galleryTimeline = "/p/api/v1/gallery/timeline"
    static let galleryRecent = "/p/api/v1/gallery/recent"

    // 地点 / 人物 / 相册 / 分类
    static let exploreGeos = "/p/api/v1/explore/geos"
    static let aiPersonList = "/p/api/v1/ai-person/list"
    static let aiPersonTimeline = "/p/api/v1/ai-person/photoLibrary/timeLine"
    static let aiPersonListMedia = "/p/api/v1/ai-person/photoLibrary/list"
    static let albumList = "/p/api/v1/album/list"
    static let albumPhotos = "/p/api/v1/album/photos"
    static let exploreTags = "/p/api/v1/explore/tags"
    static let mediaCategoryList = "/p/api/v1/media_category/list"
    static let smartCategories = "/p/api/v1/ai-smart-rec/categories"
    static let searchResults = "/p/api/v1/search/results"

    // 详情
    static let photoDetail = "/p/api/v1/photo/detail/{id}"

    // 媒体流
    static let photoStream = "/p/api/v1/stream/p/t/{id}/{tier}/{uuid}"
    static let videoStream = "/p/api/v1/stream/v/{id}"
}
