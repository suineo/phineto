import UIKit

/// 时间流 / 分类网格的 Compositional Layout 工厂。
///
/// 几何取自 `AppConfig.Grid`（HIG 四列：410×231，横距 40，左右 80，上下 60）。
/// 这里只产出布局，不写颜色、焦点样式。
///
/// 2026-12-15 第二次修正（真机两轮仍偏右后）：
/// 左右位置改由「视图层固定容器」保证——collection view 贴在 80/80 的容器里，
/// section 左右 inset 为 0，item 用 fractionalWidth(1/4) 均分。
/// 这样水平位置只有一处来源（容器 frame），布局内部再怎么算都只会得到
/// (容器宽 - 3×间距) / 4 的等宽列，不可能单侧偏。
enum TimelineLayout {

    static let dayHeaderKind = "timeline-day-header"

    /// 焦点放大的溢出留白（pt）。
    /// 系统焦点效果会让瓦片向外扩约 5%~10%，如果 collection view 的边界刚好贴着
    /// 80pt 页边距，最左/最右列的放大就会被裁掉两个圆角（真机已复现）。
    /// 解决办法：网格容器向内缩 80-30=50，section 再补回 30 —— 视觉边距仍是 80，
    /// 但裁剪边界外扩了 30pt，放大不再被切。
    static let focusBleed: CGFloat = 30

    /// 时间流：按日分段的 4 列瓦片网格。
    static func makeTimelineLayout() -> UICollectionViewCompositionalLayout {
        makeSections { section in
            let header = NSCollectionLayoutBoundarySupplementaryItem(
                layoutSize: NSCollectionLayoutSize(widthDimension: .fractionalWidth(1.0),
                                                   heightDimension: .absolute(58)),
                elementKind: dayHeaderKind,
                alignment: .top)
            // 官方（tvOS 13+）：pinToVisibleBounds = true 让日头钉在滚动可见边界，
            // zIndex 要大于 1 才会盖在内容之上 —— 这就是「日期上滚后停住」的官方做法，
            // 不需要任何手写吸顶逻辑。
            header.pinToVisibleBounds = true
            header.zIndex = 10
            section.boundarySupplementaryItems = [header]
            section.contentInsets = NSDirectionalEdgeInsets(
                top: 30,
                leading: focusBleed,
                bottom: 10,
                trailing: focusBleed)
            section.supplementariesFollowContentInsets = false
        }
    }

    /// 二级分类网格：单 section，无日头。
    static func makeCategoryLayout() -> UICollectionViewCompositionalLayout {
        makeSections { section in
            section.contentInsets = NSDirectionalEdgeInsets(
                top: 20,
                leading: focusBleed,
                bottom: AppConfig.Grid.bottomInset,
                trailing: focusBleed)
        }
    }

    // MARK: - 私有

    private static func makeSections(
        _ configure: (NSCollectionLayoutSection) -> Void
    ) -> UICollectionViewCompositionalLayout {
        let itemSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1.0 / CGFloat(AppConfig.Grid.columns)),
            heightDimension: .absolute(AppConfig.Grid.tileHeight))
        let item = NSCollectionLayoutItem(layoutSize: itemSize)
        item.contentInsets = NSDirectionalEdgeInsets(top: 0,
                                                     leading: 0,
                                                     bottom: 0,
                                                     trailing: 0)

        let groupSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1.0),
            heightDimension: .absolute(AppConfig.Grid.tileHeight))
        let group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize,
                                                        subitems: [item])
        group.interItemSpacing = .fixed(AppConfig.Grid.horizontalSpacing)

        let section = NSCollectionLayoutSection(group: group)
        section.interGroupSpacing = AppConfig.Grid.verticalSpacing
        configure(section)

        let layout = UICollectionViewCompositionalLayout(section: section)
        layout.configuration.contentInsetsReference = .none
        return layout
    }
}