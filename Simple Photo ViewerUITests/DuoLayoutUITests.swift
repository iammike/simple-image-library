//
//  DuoLayoutUITests.swift
//  Simple Photo ViewerUITests
//
//  iPhone Duo lays toolbars out vertically: on its outer screen, and on its inner
//  screen held sideways, the system moves every app's toolbar buttons into a column
//  down the side of the screen. These check that ours go there too, and that
//  nothing leaves an empty bar across the top.
//
//  XCTest cannot fold a simulator, so each test asks quern (the local debug server,
//  localhost:9110) to move the hinge before it launches the app: the same thing
//  Device Hub's fold controls do. One test per pose.
//
//  On a simulator with one screen they skip, so the regular iPhone and iPad runs
//  pass over them. On a Duo they fail if quern is not running, rather than quietly
//  leaving the fold untested.
//
//  The column is found from where the system put the gear, beside the album list
//  rather than above it, not from coordinates.
//

import XCTest

final class DuoLayoutUITests: ViewerUITestCase {

    /// Before the photo fixture: a one-screen simulator skips without seeding.
    override func setUpWithError() throws {
        try Hinge.requireFoldable()
        try super.setUpWithError()
    }

    // MARK: Poses

    func testClosedUpright() throws {
        try check(Hinge.Pose(fold: "closed", orientation: "portrait"))
    }

    func testClosedSidewaysLeft() throws {
        try check(Hinge.Pose(fold: "closed", orientation: "landscape-left"))
    }

    func testClosedSidewaysRight() throws {
        try check(Hinge.Pose(fold: "closed", orientation: "landscape-right"))
    }

    /// Unfolded and held "portrait", the inner screen's interface is sideways.
    func testOpenInnerScreenSideways() throws {
        try check(Hinge.Pose(fold: "open", orientation: "portrait"))
    }

    func testFlat() throws {
        try check(Hinge.Pose(fold: "flat", orientation: "portrait"))
    }

    /// Unfolded and turned, the inner screen is upright and as wide as a small iPad
    /// in portrait: no column, the album list behind the sidebar button, and the
    /// buttons in the bar across the top.
    func testOpenInnerScreenUpright() throws {
        let pose = Hinge.Pose(fold: "open", orientation: "landscape-left")
        try Hinge.set(pose)
        let app = ViewerApp.launch(screen: .viewer, orientation: pose.deviceOrientation)
        XCTAssertTrue(app.waitForThumbnails(atLeast: 1, timeout: 20), "No photo grid")

        openFirstPhoto(in: app)
        let close = app.buttons["Close"]
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        XCTAssertLessThan(close.frame.maxY, 120, "Close at \(close.frame) is not in the bar at the top")
        close.tap()
        XCTAssertTrue(app.waitForDisappearance(of: close, timeout: 10), "Close did not leave the viewer")
    }

    override class func tearDown() {
        // Leave the simulator as the next run expects to find it.
        try? Hinge.set(Hinge.Pose(fold: "closed", orientation: "portrait"))
        super.tearDown()
    }

    // MARK: Checks

    /// Every pose with a toolbar column: the gear and the viewer's Close are in it,
    /// and the photo grid starts at the top of the screen.
    private func check(_ pose: Hinge.Pose, file: StaticString = #filePath, line: UInt = #line) throws {
        try Hinge.set(pose)
        let app = ViewerApp.launch(screen: .viewer, orientation: pose.deviceOrientation)
        XCTAssertTrue(app.staticTexts["Albums"].waitForExistence(timeout: 20), "No album list", file: file, line: line)

        // Two panes side by side show the first album's photos with no tap needed.
        let twoPanes = app.waitForThumbnails(atLeast: 1, timeout: 3)
        let column = gearIsInTheColumn(app, twoPanes: twoPanes)

        app.staticTexts["Fixture Charlie"].tap()
        XCTAssertTrue(app.waitForThumbnails(atLeast: 1, timeout: 15))
        gridStartsAtTheTop(app)

        openFirstPhoto(in: app)
        let close = app.buttons["Close"]
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        XCTAssertTrue(column.contains(close.frame.midX), "Close at \(close.frame) is not in the column at \(column)")
        close.tap()
        XCTAssertTrue(app.waitForDisappearance(of: close, timeout: 10), "Close did not leave the viewer")
    }

    /// The gear goes in the column like any toolbar button. Two panes keep it at the
    /// top of the album pane, as Apple lays out a split view's leading pane (and as
    /// the iPad always has). Returns the column's horizontal extent.
    private func gearIsInTheColumn(_ app: XCUIApplication, twoPanes: Bool) -> ClosedRange<CGFloat> {
        let gear = app.buttons["Open Setup"].firstMatch
        XCTAssertTrue(gear.waitForExistence(timeout: 10), "No gear")
        let window = app.windows.firstMatch.frame

        if twoPanes {
            XCTAssertLessThanOrEqual(gear.frame.maxY, app.staticTexts["Albums"].frame.minY + 1,
                                     "Expected the gear at the top of the album pane")
            // The column is past where the photo grid ends.
            let gridEnd = photos(in: app).map(\.frame.maxX).max() ?? window.maxX
            XCTAssertLessThan(gridEnd, window.maxX - 30, "The photo grid runs to the edge: no column beside it")
            return gridEnd...window.maxX
        }

        // An album row stands in for the list's content: the list itself scrolls
        // under the column, so its frame is the whole screen.
        let row = app.buttons["Fixture Charlie"].firstMatch.frame
        let g = gear.frame
        XCTAssertTrue(g.maxX <= row.minX + 1 || g.minX >= row.maxX - 1,
                      "The gear at \(g) is not in a column beside the album rows at \(row)")
        return (g.minX - 8)...(g.maxX + 8)
    }

    /// With the bar's buttons gone to the column, the bar across the top of the grid
    /// is empty; the photos start at the top rather than under a black strip.
    private func gridStartsAtTheTop(_ app: XCUIApplication) {
        let first = photos(in: app).map(\.frame).min { $0.minY < $1.minY }
        // The grid's own padding is 16pt; anything near a bar's height above that
        // means an empty bar is still reserving the top.
        XCTAssertNotNil(first)
        XCTAssertLessThanOrEqual(first?.minY ?? .infinity, 24, "Empty strip above the grid: first photo at \(first ?? .zero)")
    }

    private func photos(in app: XCUIApplication) -> [XCUIElement] {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Photo'")).allElementsBoundByIndex
    }

    private func openFirstPhoto(in app: XCUIApplication) {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Photo'")).element(boundBy: 0).tap()
    }
}

/// The Duo simulator's hinge, moved through quern's REST API.
private enum Hinge {

    struct Pose {
        /// quern's poses: closed (the cover lit), open (130°, the inner panel), flat.
        let fold: String
        /// The physical orientation, as Device Hub names it.
        let orientation: String

        /// The same orientation for XCUIDevice, so a launch does not turn it back.
        var deviceOrientation: UIDeviceOrientation {
            switch orientation {
            case "landscape-left": return .landscapeLeft
            case "landscape-right": return .landscapeRight
            default: return .portrait
            }
        }
    }

    private static let environment = ProcessInfo.processInfo.environment
    private static let server = URL(string: "http://localhost:9110/api/v1/device/hinge")!
    private static var udid: String? { environment["SIMULATOR_UDID"] }

    /// Simulator processes can read the Mac's files; quern keeps its key in its state.
    private static var apiKey: String? {
        if let key = environment["QUERN_API_KEY"] { return key }
        guard let home = environment["SIMULATOR_HOST_HOME"],
              let data = FileManager.default.contents(atPath: home + "/.quern/state.json"),
              let state = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        return state["api_key"] as? String
    }

    /// Skips the test on a simulator with no hinge; fails on a Duo quern cannot reach.
    static func requireFoldable() throws {
        _ = try call("GET", query: true)
    }

    /// Folds and turns the simulator.
    static func set(_ pose: Pose) throws {
        _ = try call("POST", body: ["pose": pose.fold, "orientation": pose.orientation])
        // Let SpringBoard finish moving to the lit panel before the app launches.
        Thread.sleep(forTimeInterval: 1.5)
    }

    private static func call(_ method: String, query: Bool = false, body: [String: String] = [:]) throws -> String {
        guard let udid else { throw XCTSkip("Not running on a simulator") }
        guard let apiKey else { throw XCTSkip("No quern API key: start quern, or set TEST_RUNNER_QUERN_API_KEY") }

        var url = server
        if query { url.append(queryItems: [URLQueryItem(name: "udid", value: udid)]) }
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.httpMethod = method
        request.setValue(apiKey, forHTTPHeaderField: "X-API-Key")
        if method == "POST" {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body.merging(["udid": udid]) { a, _ in a })
        }

        let (status, text, error) = send(request)
        if let error {
            // A one-screen simulator has nothing to fold; a Duo needs quern.
            if isDuo { throw Failure("quern is not answering at localhost:9110, so the Duo cannot be folded: \(error)") }
            throw XCTSkip("quern is not running")
        }
        if text.contains("only a foldable simulator") { throw XCTSkip("Not a foldable simulator") }
        guard status == 200 else { throw Failure("quern hinge \(method) \(body) failed: \(status) \(text)") }
        return text
    }

    struct Failure: Error, CustomStringConvertible {
        let description: String
        init(_ description: String) { self.description = description }
    }

    private static var isDuo: Bool {
        (environment["SIMULATOR_DEVICE_NAME"] ?? "").contains("Duo")
    }

    private static func send(_ request: URLRequest) -> (Int, String, Error?) {
        let done = DispatchSemaphore(value: 0)
        var result: (Int, String, Error?) = (0, "", nil)
        URLSession.shared.dataTask(with: request) { data, response, error in
            result = ((response as? HTTPURLResponse)?.statusCode ?? 0,
                      data.flatMap { String(data: $0, encoding: .utf8) } ?? "",
                      error)
            done.signal()
        }.resume()
        done.wait()
        return result
    }
}
