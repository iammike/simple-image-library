//
//  ThumbnailGridLayout.swift
//  Simple Photo Viewer
//

import CoreGraphics

/// How many photos sit across the grid, and how big each one is, for the width the
/// grid actually has. It is worked out from that width rather than from the device or
/// the size class, because the same size class covers very different widths: an iPad
/// photo pane, a split-screen iPad, and a foldable iPhone open or closed.
///
/// Cells always fill their column, so the row runs edge to edge with even gaps.
struct ThumbnailGridLayout: Equatable {
    /// A cell never shrinks below this, which keeps photos big enough to recognise
    /// and to hit with a finger.
    static let minimumSide: CGFloat = 110
    /// Past this the grid adds a column instead of growing the cells further.
    static let maximumSide: CGFloat = 200
    /// Until the cap is reached, aim for roughly four across. Narrow grids get three.
    static let targetColumns: CGFloat = 4.5
    static let spacing: CGFloat = 8

    let columns: Int
    let side: CGFloat

    /// - Parameter width: the width available to the cells, after the grid's padding.
    init(width: CGFloat) {
        let spacing = Self.spacing
        guard width > 0 else {
            columns = 1
            side = 0
            return
        }

        let target = min(Self.maximumSide, max(Self.minimumSide, width / Self.targetColumns))
        let fit = Int(((width + spacing) / (target + spacing)).rounded(.down))
        let columns = max(1, fit)

        self.columns = columns
        self.side = ((width - spacing * CGFloat(columns - 1)) / CGFloat(columns)).rounded(.down)
    }
}
