//
//  DuoLayoutUITests.swift
//  Simple Photo ViewerUITests
//
//  iPhone Duo lays toolbars out vertically: on its outer screen, and on its inner
//  screen held sideways, the system moves every app's toolbar buttons into a column
//  down the side of the screen. These check that ours go there too, and that
//  nothing leaves an empty bar across the top.
//
//  The column is found from where the system put the gear, beside the album list
//  rather than above it, not from coordinates. Tests cannot fold the simulator, so
//  a run per pose sets the hinge first (Device Hub, or quern's set_hinge) and says
//  what to expect:
//
//    TEST_RUNNER_DUO_ORIENTATION = portrait | landscapeLeft | landscapeRight
//    TEST_RUNNER_DUO_COLUMN      = 1 where the pose has a toolbar column, 0 where not
//
//  Without DUO_COLUMN they skip, so the regular iPhone and iPad runs pass over them.
//

import XCTest

final class DuoLayoutUITests: ViewerUITestCase {

    private var environment: [String: String] { ProcessInfo.processInfo.environment }

    private func launch() -> XCUIApplication {
        let orientation: UIDeviceOrientation
        switch environment["DUO_ORIENTATION"] {
        case "landscapeLeft": orientation = .landscapeLeft
        case "landscapeRight": orientation = .landscapeRight
        default: orientation = .portrait
        }
        return ViewerApp.launch(screen: .viewer, orientation: orientation)
    }

    /// Whether this pose has a toolbar column, as the run says. The tests skip on a
    /// run that does not say: the regular iPhone and iPad runs. (SpringBoard's status
    /// bar is no guide: it reports its frame unrotated on a panel turned sideways.)
    @discardableResult
    private func expectsColumn() throws -> Bool {
        switch environment["DUO_COLUMN"] {
        case "1": return true
        case "0": throw XCTSkip("No toolbar column in this pose; the iPhone and iPad tests cover it")
        default: throw XCTSkip("Duo pose runs only; set TEST_RUNNER_DUO_COLUMN")
        }
    }

    /// An album row, standing in for the list's content: the list itself scrolls
    /// under the column, so its frame is the whole screen.
    private func albumRow(in app: XCUIApplication) -> CGRect {
        app.buttons["Fixture Charlie"].firstMatch.frame
    }

    /// Two panes side by side: albums and their photos, with no tap needed.
    private func showsTwoPanes(_ app: XCUIApplication) -> Bool {
        app.waitForThumbnails(atLeast: 1, timeout: 3)
    }

    /// The column's horizontal extent, from the app's own content. Two panes: from
    /// where the photo grid ends to the screen's edge. One pane: where the gear sits,
    /// which must be beside the album rows rather than above them.
    private func column(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> ClosedRange<CGFloat>? {
        let window = app.windows.firstMatch.frame
        if showsTwoPanes(app) {
            let photos = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label == 'Photo'"))
                .allElementsBoundByIndex.map(\.frame)
            let gridEnd = photos.map(\.maxX).max() ?? window.maxX
            XCTAssertLessThan(gridEnd, window.maxX - 30, "The photo grid runs to the edge: no column beside it", file: file, line: line)
            return gridEnd...window.maxX
        }
        let gear = app.buttons["Open Setup"].firstMatch
        XCTAssertTrue(gear.waitForExistence(timeout: 10), "No gear", file: file, line: line)
        let list = albumRow(in: app)
        let g = gear.frame
        let beside = g.maxX <= list.minX + 1 || g.minX >= list.maxX - 1
        XCTAssertTrue(beside, "The gear at \(g) is not in a column beside the album rows at \(list)", file: file, line: line)
        return beside ? (g.minX - 8)...(g.maxX + 8) : nil
    }

    /// The gear goes in the column like any toolbar button. Two panes keep it at the
    /// top of the album pane, as Apple lays out a split view's leading pane (and as
    /// the iPad always has). Where there is no column it stays in the bar above.
    func testGearIsInTheToolbarColumn() throws {
        try expectsColumn()
        let app = launch()
        XCTAssertTrue(app.staticTexts["Albums"].waitForExistence(timeout: 20))
        let expected = try expectsColumn()
        let gear = app.buttons["Open Setup"].firstMatch
        XCTAssertTrue(gear.waitForExistence(timeout: 10))

        if expected && !showsTwoPanes(app) {
            let list = albumRow(in: app), g = gear.frame
            XCTAssertTrue(g.maxX <= list.minX + 1 || g.minX >= list.maxX - 1,
                          "The gear at \(g) is not in a column beside the album rows at \(list)")
        } else {
            XCTAssertLessThanOrEqual(gear.frame.maxY, app.staticTexts["Albums"].frame.minY + 1,
                                     "Expected the gear at the top of the album pane")
        }
    }

    /// The photo viewer's Close goes in the same column as the gear.
    func testViewerCloseIsInTheToolbarColumn() throws {
        try expectsColumn()
        let app = launch()
        XCTAssertTrue(app.staticTexts["Albums"].waitForExistence(timeout: 20))
        guard try expectsColumn(), let column = column(in: app) else { return }

        app.staticTexts["Fixture Charlie"].tap()
        XCTAssertTrue(app.waitForThumbnails(atLeast: 1, timeout: 15))
        app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Photo'")).element(boundBy: 0).tap()

        let close = app.buttons["Close"]
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        XCTAssertTrue(column.contains(close.frame.midX), "Close at \(close.frame) is not in the column at \(column)")

        close.tap()
        XCTAssertTrue(app.waitForDisappearance(of: close, timeout: 10), "Close did not leave the viewer")
    }

    /// With the bar's buttons gone to the column, the bar across the top of the grid
    /// is empty; the photos start at the top rather than under a black strip.
    func testGridStartsAtTheTopOfTheScreen() throws {
        try expectsColumn()
        let app = launch()
        XCTAssertTrue(app.staticTexts["Albums"].waitForExistence(timeout: 20))
        guard try expectsColumn() else { return }

        app.staticTexts["Fixture Charlie"].tap()
        XCTAssertTrue(app.waitForThumbnails(atLeast: 1, timeout: 15))
        let first = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == 'Photo'"))
            .allElementsBoundByIndex
            .map(\.frame)
            .min { $0.minY < $1.minY }

        // The grid's own padding is 16pt; anything near a bar's height above that
        // means an empty bar is still reserving the top.
        XCTAssertNotNil(first)
        XCTAssertLessThanOrEqual(first?.minY ?? .infinity, 24, "Empty strip above the grid: first photo at \(first ?? .zero)")
    }
}
