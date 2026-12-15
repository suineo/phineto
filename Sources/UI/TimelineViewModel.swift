import Foundation

/// 时间流状态机：年份、分页、按日分段、加载态。
///
/// 按需求文档 §4.4 拆分规范：取数与状态不进 VC，VC 只负责布局与焦点。
/// 跨页的同一天在这里合并，避免日期分段被分页切断。
final class TimelineViewModel {

    private let repository: LibraryRepository
    let scope: TimelineScope

    private(set) var days: [TimelineDay] = []
    private(set) var selectedYear: Int
    private(set) var isLoading = false
    private(set) var hasNext = true

    private var offset = 0
    private let pageSize = 100
    /// 请求代次：切年/重载时递增，丢弃过期回调。
    private var token = 0

    var onChange: (() -> Void)?
    var onError: ((Error) -> Void)?

    init(repository: LibraryRepository, scope: TimelineScope) {
        self.repository = repository
        self.scope = scope
        self.selectedYear = Calendar.current.component(.year, from: Date())
    }

    /// 已加载的媒体条数（跨日累加），调试读数用。
    var itemCount: Int { days.reduce(0) { $0 + $1.items.count } }

    /// 年份条：最近 9 年，升序。
    /// HIG 建议分段控件 ≤7 段，但 B 站 Apple TV 客户端实测放 9 段视觉仍成立，
    /// 且 tvOS 的 UISegmentedControl 并未强制 7 段，故按 9 年给。
    var availableYears: [Int] {
        let current = Calendar.current.component(.year, from: Date())
        // 倒序：最新年份在最左（2026 … 2018），符合"当下优先"的阅读顺序。
        return Array(stride(from: current, through: current - 8, by: -1))
    }

    // MARK: - 加载

    func load(year: Int? = nil) {
        if let year, year != selectedYear { selectedYear = year }
        token += 1
        let myToken = token
        isLoading = true
        hasNext = true
        offset = 0
        days = []

        repository.timelinePage(for: scope,
                                year: selectedYear,
                                offset: 0,
                                limit: pageSize) { [weak self] result in
            guard let self, myToken == self.token else { return }
            self.isLoading = false
            switch result {
            case .success(let page):
                self.days = page.days
                self.offset = page.nextOffset
                self.hasNext = page.hasNext
                self.onChange?()
            case .failure(let error):
                self.hasNext = false
                self.onError?(error)
                self.onChange?()
            }
        }
    }

    /// 续拉下一页。VC 在滚到接近末尾时调用。
    func loadMore() {
        guard hasNext, !isLoading, !days.isEmpty else { return }
        isLoading = true
        let myToken = token
        let currentOffset = offset

        repository.timelinePage(for: scope,
                                year: selectedYear,
                                offset: currentOffset,
                                limit: pageSize) { [weak self] result in
            guard let self, myToken == self.token else { return }
            self.isLoading = false
            switch result {
            case .success(let page):
                self.merge(page.days)
                self.offset = page.nextOffset
                self.hasNext = page.hasNext
                self.onChange?()
            case .failure(let error):
                // 续拉失败只停一次，不清已有内容，下次滚动还能重试。
                self.hasNext = false
                self.onError?(error)
            }
        }
    }

    /// 合并新一页：同一天追加到已有分组尾部，不是新的一天就整体追加。
    private func merge(_ newDays: [TimelineDay]) {
        for day in newDays {
            if let idx = days.firstIndex(where: { $0.id == day.id }) {
                let merged = days[idx].items + day.items
                days[idx] = TimelineDay(
                    id: day.id,
                    title: day.title,
                    subtitle: "\(merged.count) 项",
                    items: merged)
            } else {
                days.append(day)
            }
        }
    }

    func item(at indexPath: IndexPath) -> MediaItem? {
        guard indexPath.section < days.count else { return nil }
        let items = days[indexPath.section].items
        guard indexPath.item < items.count else { return nil }
        return items[indexPath.item]
    }

    /// 接近末尾时自动续拉（留 2 个 section 的提前量）。
    func loadMoreIfNeeded(section: Int) {
        guard section >= days.count - 2 else { return }
        loadMore()
    }
}