import UIKit

/// 时间流 / 分类网格的 Compositional Layout 工厂。
///
/// 几何取自 `AppConfig.Grid`（HIG 四列：410×231，横距 40，左右 80，上下 60）。
/// 这里只产出布局，不写颜色、焦点样式。
enum TimelineLayout {

    /// 标准 4 列瓦片网格。
    static func makeGridLayout() -> UICollectionViewCompositionalLayout {
        let grid = AppConfig.Grid

        let itemSize = NSCollectionLayoutSize(
            widthDimension: .absolute(grid.tileWidth),
            heightDimension: .absolute(grid.tileHeight))
        let item = NSCollectionLayoutItem(layoutSize: itemSize)

        let groupSize = NSCollectionLayoutSize(
            widthDimension: .absolute(grid.tileWidth * CGFloat(grid.columns)
                                      + grid.horizontalSpacing * CGFloat(grid.columns - 1)),
            heightDimension: .absolute(grid.tileHeight))
        let group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize,
                                                      subitem: item,
                                                      count: grid.columns)
        group.interItemSpacing = .fixed(grid.horizontalSpacing)

        let section = NSCollectionLayoutSection(group: group)
        section.interGroupSpacing = grid.verticalSpacing
        section.contentInsets = NSDirectionalEdgeInsets(
            top: grid.topInset,
            leading: grid.sideInset,
            bottom: grid.bottomInset,
            trailing: grid.sideInset)

        return UICollectionViewCompositionalLayout(section: section)
    }
}
