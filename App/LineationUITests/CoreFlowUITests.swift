import XCTest

/// Walks the first-run journey and the core flow on a simulator, saving a screenshot of each screen in light and dark.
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

    private func launch(_ appearance: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-LNInMemory", "YES", "-LNAppearance", appearance, "-LNShowWelcome", "YES"]
        app.launch()
        return app
    }

    private func writeAndPress(_ appearance: String) {
        let app = launch(appearance)
        let start = element(app, "startWriting")
        XCTAssertTrue(start.waitForExistence(timeout: 10), "The welcome didn't appear")
        shot(app, "\(appearance)-01-welcome")
        start.tap()

        let title = element(app, "poemTitle")
        XCTAssertTrue(title.waitForExistence(timeout: 10), "The editor didn't open")
        shot(app, "\(appearance)-02-editor-empty")
        title.tap()
        title.typeText("Low Tide")

        let body = element(app, "poemBody")
        body.tap()
        body.typeText("The harbor empties like a held breath,\nboats leaning on their own reflections, gulls rehearsing the same three notes")
        element(app, "keyboardStanza").tap()
        body.typeText("I came down to the water to be told")
        shot(app, "\(appearance)-03-editor-typing")

        element(app, "keyboardDone").tap()
        sleep(1)
        shot(app, "\(appearance)-04-editor-resting")

        element(app, "openPress").tap()
        let close = element(app, "closePress")
        XCTAssertTrue(close.waitForExistence(timeout: 10), "The Press didn't open")
        shot(app, "\(appearance)-05-press")
        app.swipeUp()
        shot(app, "\(appearance)-06-press-lower")
        close.tap()

        let versions = element(app, "openVersions")
        XCTAssertTrue(versions.waitForExistence(timeout: 5))
        versions.tap()
        shot(app, "\(appearance)-07-versions")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(element(app, "newPoem").waitForExistence(timeout: 10))
        shot(app, "\(appearance)-08-notebook")

        app.buttons["Settings"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 10))
        shot(app, "\(appearance)-09-settings")
        app.buttons["Done"].tap()
    }

    func testJourneyLight() { writeAndPress("light") }
    func testJourneyDark() { writeAndPress("dark") }

    func testExamplePathAndEmptyNotebook() {
        let app = launch("light")
        let example = element(app, "seeExample")
        XCTAssertTrue(example.waitForExistence(timeout: 10))
        example.tap()
        XCTAssertTrue(element(app, "poemTitle").waitForExistence(timeout: 10), "The example didn't open")
        shot(app, "light-10-example")
        element(app, "openPress").tap()
        XCTAssertTrue(element(app, "closePress").waitForExistence(timeout: 10))
        shot(app, "light-11-example-press")
    }
}
