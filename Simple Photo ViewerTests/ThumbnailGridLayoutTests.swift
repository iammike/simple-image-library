//
//  ThumbnailGridLayoutTests.swift
//  Simple Photo ViewerTests
//

import XCTest
@testable import Simple_Photo_Viewer

final class ThumbnailGridLayoutTests: XCTestCase {
    private typealias Layout = ThumbnailGridLayout

    /// The cells and the gaps between them use the whole width, so a row has no
    /// leftover strip at the end. That strip is what the fixed 200pt iPad cell left.
    private func assertFillsRow(_ layout: Layout, width: CGFloat, file: StaticString = #filePath, line: UInt = #line) {
        let used = layout.side * CGFloat(layout.columns) + Layout.spacing * CGFloat(layout.columns - 1)
        XCTAssertLessThanOrEqual(used, width, file: file, line: line)
        XCTAssertGreaterThan(used, width - CGFloat(layout.columns), "Row leaves a gap", file: file, line: line)
    }

    func testSmallestPhonesKeepTwoAcross() {
        // iPhone SE and mini: three would fall under the minimum, as it did before.
        let layout = Layout(width: 343)
        XCTAssertEqual(layout.columns, 2)
        assertFillsRow(layout, width: 343)
    }

    func testPhonesKeepThreeAcross() {
        // Content widths after 16pt padding: standard and large iPhones.
        for width: CGFloat in [361, 408] {
            let layout = Layout(width: width)
            XCTAssertEqual(layout.columns, 3, "width \(width)")
            assertFillsRow(layout, width: width)
        }
    }

    func testFoldableOuterAndInnerDisplays() {
        let closed = Layout(width: 434)   // about 466pt wide, folded
        let open = Layout(width: 637)     // about 669pt wide, unfolded
        XCTAssertEqual(closed.columns, 3)
        XCTAssertEqual(open.columns, 4)
        XCTAssertGreaterThanOrEqual(open.side, closed.side, "Opening the phone shrank the photos")
        assertFillsRow(closed, width: 434)
        assertFillsRow(open, width: 637)
    }

    func testWideIPadPaneKeepsCellsNearTheOldSize() {
        let layout = Layout(width: 968)
        XCTAssertEqual(layout.columns, 4, "The iPad pane had four across before")
        assertFillsRow(layout, width: 968)
    }

    func testCellsNeverDropBelowTheMinimum() {
        for width: CGFloat in stride(from: 110, through: 1400, by: 7) {
            let layout = Layout(width: width)
            XCTAssertGreaterThanOrEqual(layout.side, Layout.minimumSide - 1, "width \(width)")
            assertFillsRow(layout, width: width)
        }
    }

    func testVeryWideGridsAddColumnsInsteadOfHugeCells() {
        let layout = Layout(width: 1300)
        XCTAssertLessThan(layout.side, Layout.maximumSide * 2)
        XCTAssertGreaterThanOrEqual(layout.columns, 6)
    }

    func testANarrowerWidthThanOneCellStillShowsOneColumn() {
        let layout = Layout(width: 80)
        XCTAssertEqual(layout.columns, 1)
        XCTAssertEqual(layout.side, 80)
    }

    func testZeroWidthDoesNotDivideByZero() {
        let layout = Layout(width: 0)
        XCTAssertEqual(layout.columns, 1)
        XCTAssertEqual(layout.side, 0)
    }
}
