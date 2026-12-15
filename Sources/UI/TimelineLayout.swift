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

    /// 时间流：按日分段的 4 列瓦片网格。
    static func makeTimelineLayout() -> UICollectionViewCompositionalLayout {
        makeSections { section in
            let header = NSCollectionLayoutBoundarySupplementaryItem(
                layoutSize: NSCollectionLayoutSize(widthDimension: .fractionalWidth(1.0),
                                                   heightDimension: .absolute(58)),
                elementKind: dayHeaderKind,
                alignment: .top)
            section.boundarySupplementaryItems = [header]
            section.contentInsets = NSDirectionalEdgeInsets(
                top: 30,
                leading: 0,
                bottom: 10,
                trailing: 0)
            section.supplementariesFollowContentInsets = false
        }
    }

    /// 二级分类网格：单 section，无日头。
    static func makeCategoryLayout() -> UICollectionViewCompositionalLayout {
        makeSections { section in
            section.contentInsets = NSDirectionalEdgeInsets(
                top: 20,
                leading: 0,
                bottom: AppConfig.Grid.bottomInset,
                trailing: 0)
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