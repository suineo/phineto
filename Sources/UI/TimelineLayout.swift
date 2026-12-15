import UIKit

/// 时间流 / 分类网格的 Compositional Layout 工厂。
///
/// 几何取自 `AppConfig.Grid`（HIG 四列：410×231，横距 40，左右 80，上下 60）。
/// 这里只产出布局，不写颜色、焦点样式。
///
/// 2026-12-15 修正：group 宽度由「absolute 1760」改为「fractional 1.0」。
/// 绝对宽度在竖向布局里会与 section 有效宽度各自计算，容易整体右移；
/// 改成填满 section 后，列宽与间距仍由 item/spacing 决定，水平位置只由 section 内边距决定。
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
                leading: AppConfig.Grid.sideInset,
                bottom: 10,
                trailing: AppConfig.Grid.sideInset)
        }
    }

    /// 二级分类网格：单 section，无日头。
    static func makeCategoryLayout() -> UICollectionViewCompositionalLayout {
        makeSections { section in
            section.contentInsets = NSDirectionalEdgeInsets(
                top: 20,
                leading: AppConfig.Grid.sideInset,
                bottom: AppConfig.Grid.bottomInset,
                trailing: AppConfig.Grid.sideInset)
        }
    }

    // MARK: - 私有

    private static func makeSections(
        _ configure: (NSCollectionLayoutSection) -> Void
    ) -> UICollectionViewCompositionalLayout {
        typealias Grid = AppConfig.Grid

        let itemSize = NSCollectionLayoutSize(
            widthDimension: .absolute(Grid.tileWidth),
            heightDimension: .absolute(Grid.tileHeight))
        let item = NSCollectionLayoutItem(layoutSize: itemSize)

        let groupSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1.0),
            heightDimension: .absolute(Grid.tileHeight))
        let group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize,
                                                        subitems: [item])
        group.interItemSpacing = .fixed(Grid.horizontalSpacing)

        let section = NSCollectionLayoutSection(group: group)
        section.interGroupSpacing = 40
        configure(section)

        return UICollectionViewCompositionalLayout(section: section)
    }
}