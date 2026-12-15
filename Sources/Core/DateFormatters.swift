import Foundation

/// 时间格式化的唯一出口。
///
/// 实测（2026-12-15）：fnOS 时间参数与返回串用的是冒号分隔
/// `YYYY:MM:DD HH:MM:SS`，不是短横线；用短横线会返回 count=0。
enum NASDateFormatter {

    /// 解析服务端原始时间串（`2026:11:21 13:10:05`）。
    static let server: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy:MM:dd HH:mm:ss"
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return f
    }()

    /// 分组用的 day key（`yyyy-MM-dd`，内部排序/去重，不上屏）。
    static func dayKey(from date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    /// 上屏日期：`2026年11月21日`。
    static func displayDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月d日"
        return f.string(from: date)
    }

    /// 上屏时间：`13:10`。
    static func displayTime(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    /// 详情页叠层：`2026年11月21日 13:10`，地点另起一行。
    static func detailLine(_ date: Date) -> String {
        "\(displayDate(date)) \(displayTime(date))"
    }

    /// 把服务端时间串转成 Date；解析失败返回 nil。
    static func date(fromServerString raw: String?) -> Date? {
        guard let raw else { return nil }
        return server.date(from: raw)
    }
}
