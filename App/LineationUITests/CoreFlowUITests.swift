import XCTest

/// Walks the core flow on a simulator and saves a screenshot of each screen, in light and dark.
final class CoreFlowUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private var shotsDir: URL? {
        ProcessInfo.processInfo.environment["SHOTS_DIR"].map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let s = app.screenshot()
        let a = XCTAttachment(screenshot: s)
        a.name = name
        a.lifetime = .keepAlways
        add(a)
        if let dir = shotsDir {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try? s.pngRepresentation.write(to: dir.appendingPathComponent("\(name).png"))
        }
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func walk(_ appearance: String) {
        let app = XCUIApplication()
        app.launchArguments = ["-LNInMemory", "YES", "-LNAppearance", appearance]
        app.launch()
        shot(app, "\(appearance)-1-notebook-empty")

        app.buttons["Settings"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 10))
        shot(app, "\(appearance)-0-settings")
        app.swipeUp()
        shot(app, "\(appearance)-0-settings-lower")
        app.buttons["Done"].tap()

        let newPoem = element(app, "newPoem")
        XCTAssertTrue(newPoem.waitForExistence(timeout: 10))
        newPoem.tap()

        let title = element(app, "poemTitle")
        XCTAssertTrue(title.waitForExistence(timeout: 10), "The editor didn't open after New poem")
        shot(app, "\(appearance)-2-editor-empty")
        title.tap()
        title.typeText("Low Tide")

        let body = element(app, "poemBody")
        XCTAssertTrue(body.waitForExistence(timeout: 5))
        body.tap()
        body.typeText("The harbor empties like a held breath,\nboats leaning on their own reflections, gulls rehearsing the same three notes\n\nI came down to the water to be told")
        shot(app, "\(appearance)-3-editor-typed")

        element(app, "openPress").tap()
        let close = element(app, "closePress")
        XCTAssertTrue(close.waitForExistence(timeout: 10), "The Press didn't open")
        shot(app, "\(appearance)-4-press")
        app.swipeUp()
        shot(app, "\(appearance)-5-press-controls")
        close.tap()

        let versions = app.buttons.matching(NSPredicate(format: "label ENDSWITH 'version' OR label ENDSWITH 'versions'")).firstMatch
        if versions.waitForExistence(timeout: 5) {
            versions.tap()
            shot(app, "\(appearance)-6-versions")
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(newPoem.waitForExistence(timeout: 10))
        shot(app, "\(appearance)-7-notebook-one-poem")

    }

    func testCoreFlowLight() { walk("light") }
    func testCoreFlowDark() { walk("dark") }
}
