import Foundation

/// 时间流按日分组后的一组内容。
struct TimelineDay: Identifiable {
    let id: String          // dateKey
    let title: String       // 上屏日期
    let subtitle: String?   // 条数 / 地点，可空
    let items: [MediaItem]
}
