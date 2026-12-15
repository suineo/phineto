import Foundation

/// 侧栏一个条目。
///
/// `action` 与 Android 版 `MenuConfig` 的 action 字符串保持一致，
/// 方便两套逻辑对照；图标优先用 SF Symbols，缺失时回退文字。
struct SidebarEntry: Identifiable {
    let action: String
    let title: String
    let systemImage: String

    var id: String { action }

    static let gallery = SidebarEntry(action: "gallery", title: "图库", systemImage: "photo.on.rectangle")
    static let places  = SidebarEntry(action: "places",  title: "地点", systemImage: "mappin.and.ellipse")
    static let people  = SidebarEntry(action: "people",  title: "人物", systemImage: "person.2")
    static let albums  = SidebarEntry(action: "albums",  title: "相册", systemImage: "folder")
    static let smart   = SidebarEntry(action: "smart",   title: "智能分类", systemImage: "sparkles")
    static let mediaTypes = SidebarEntry(action: "media_types", title: "媒体类型", systemImage: "film")
    static let recent  = SidebarEntry(action: "recent", title: "最近添加", systemImage: "clock.arrow.circlepath")
    static let settings = SidebarEntry(action: "settings", title: "设置", systemImage: "gearshape")

    /// 本轮定稿的常驻项顺序（搜索 / 文件 / 共享已确认不做）。
    static let defaults: [SidebarEntry] = [
        .gallery, .places, .smart, .people, .albums, .mediaTypes, .recent, .settings
    ]
}
