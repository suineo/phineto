import UIKit

/// 时间流 / 分类网格的 Compositional Layout 工厂。
///
/// 几何取自 `AppConfig.Grid`（HIG 四列：410×231，横距 40，左右 80，上下 60）。
/// 这里只产出布局，不写颜色、焦点样式。
enum TimelineLayout {

    /// 标准 4 列瓦片网格。
    static func makeGridLayout() -> UICollectionViewCompositionalLayout {
        typealias Grid = AppConfig.Grid

        let itemSize = NSCollectionLayoutSize(
            widthDimension: .absolute(Grid.tileWidth),
            heightDimension: .absolute(Grid.tileHeight))
        let item = NSCollectionLayoutItem(layoutSize: itemSize)

        let groupWidth = Grid.tileWidth * CGFloat(Grid.columns)
            + Grid.horizontalSpacing * CGFloat(Grid.columns - 1)
        let groupSize = NSCollectionLayoutSize(
            widthDimension: .absolute(groupWidth),
            heightDimension: .absolute(Grid.tileHeight))
        let group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitems: [item])
        group.interItemSpacing = .fixed(Grid.horizontalSpacing)

        let section = NSCollectionLayoutSection(group: group)
        section.interGroupSpacing = Grid.verticalSpacing
        section.contentInsets = NSDirectionalEdgeInsets(
            top: Grid.topInset,
            leading: Grid.sideInset,
            bottom: Grid.bottomInset,
            trailing: Grid.sideInset)

        return UICollectionViewCompositionalLayout(section: section)
    }
}
