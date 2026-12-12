//
//  DuoLayoutUITests.swift
//  Simple Photo ViewerUITests
//
//  iPhone Duo puts the status bar in a column down the side of the screen (its outer
//  screen, and its inner screen held sideways), and the system moves every app's
//  toolbar buttons into that column. These check that ours go there too, and that
//  nothing leaves an empty bar across the top.
//
//  The column is found from the system's own status bar, not from coordinates, so
//  the tests hold in any pose that has one. Where there is none (iPhone, iPad, the
//  Duo's inner screen held upright) they skip.
//

import XCTest

final class DuoLayoutUITests: ViewerUITestCase {

    /// Tests cannot fold the simulator, so a run per pose sets the hinge first (Device
    /// Hub, or quern's set_hinge) and says which way up the device is held:
    /// TEST_RUNNER_DUO_ORIENTATION=landscapeLeft|landscapeRight|portrait. Without it
    /// the device is held upright, which unfolded shows the inner screen sideways.
    private func launch() -> XCUIApplication {
        let orientation: UIDeviceOrientation
        switch ProcessInfo.processInfo.environment["DUO_ORIENTATION"] {
        case "landscapeLeft": orientation = .landscapeLeft
        case "landscapeRight": orientation = .landscapeRight
        default: orientation = .portrait
        }
        return ViewerApp.launch(screen: .viewer, orientation: orientation)
    }

    /// The status bar, when the system shows it as a column rather than a strip
    /// across the top.
    private func statusColumn() throws -> CGRect {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let column = springboard.statusBars.allElementsBoundByIndex
            .map(\.frame)
            .first { $0.height > $0.width && $0.width > 0 }
        guard let column else {
            throw XCTSkip("No vertical status column in this pose; Duo-only layout")
        }
        return column
    }

    private func assertInColumn(_ element: XCUIElement, _ column: CGRect, _ what: String,
                                file: StaticString = #filePath, line: UInt = #line) {
        let frame = element.frame
        XCTAssertTrue(
            frame.midX >= column.minX && frame.midX <= column.maxX,
            "\(what) at \(frame) is not in the status column at \(column)",
            file: file, line: line
        )
    }

    /// The gear goes in the column, under the status items, like any toolbar button.
    func testGearIsInTheStatusColumn() throws {
        let app = launch()
        XCTAssertTrue(app.staticTexts["Albums"].waitForExistence(timeout: 20))
        let column = try statusColumn()

        let gear = app.buttons["Open Setup"].firstMatch
        XCTAssertTrue(gear.waitForExistence(timeout: 10))
        assertInColumn(gear, column, "The gear")
    }

    /// The photo viewer's Close goes in the column too, at the top.
    func testViewerCloseIsInTheStatusColumn() throws {
        let app = launch()
        XCTAssertTrue(app.staticTexts["Albums"].waitForExistence(timeout: 20))
        let column = try statusColumn()

        app.staticTexts["Fixture Charlie"].tap()
        XCTAssertTrue(app.waitForThumbnails(atLeast: 1, timeout: 15))
        app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Photo'")).element(boundBy: 0).tap()

        let close = app.buttons["Close"]
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        assertInColumn(close, column, "Close")

        close.tap()
        XCTAssertTrue(app.waitForDisappearance(of: close, timeout: 10), "Close did not leave the viewer")
    }

    /// With the bar's buttons gone to the column, the bar across the top of the grid
    /// is empty; the photos start at the top rather than under a black strip.
    func testGridStartsAtTheTopOfTheScreen() throws {
        let app = launch()
        XCTAssertTrue(app.staticTexts["Albums"].waitForExistence(timeout: 20))
        _ = try statusColumn()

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
