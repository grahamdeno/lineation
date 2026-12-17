import XCTest

/// The unlock sheet as a buyer sees it, priced by the local store (the scheme's StoreKit configuration).
/// Its pictures are the in-app purchase review screenshot for App Store Connect. Run by the ux-audit workflow
/// (config "store"); uploads nothing.
final class StoreUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = true
    }

    func testUnlockSheetForReview() {
        for look in ["light", "dark"] {
            let app = XCUIApplication()
            app.launchArguments = ["-LNInMemory", "YES", "-LNHideTips", "YES", "-LNSkipPressSetup", "YES",
                                   "-LNForceLocked", "YES", "-LNDemoData", "heavy", "-LNAppearance", look]
            app.launch()
            guard app.buttons["Settings"].firstMatch.waitForExistence(timeout: 15) else {
                check(false, look, "Settings is reachable"); app.terminate(); continue
            }
            app.buttons["Settings"].firstMatch.tap()
            var tries = 0
            while !app.buttons["papersPage"].isHittable && tries < 4 { app.swipeUp(); tries += 1 }
            guard app.buttons["papersPage"].waitForExistence(timeout: 5) else {
                check(false, look, "Papers and typefaces is in Settings"); app.terminate(); continue
            }
            app.buttons["papersPage"].tap()
            let open = app.buttons["More papers and typefaces"]
            guard open.waitForExistence(timeout: 5) else {
                check(false, look, "the unlock sheet can be opened"); app.terminate(); continue
            }
            open.tap()
            let price = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Unlock for'")).firstMatch
            let priced = price.waitForExistence(timeout: 15)
            check(priced, look, "the unlock sheet shows the price from the store (\(priced ? price.label : "no price"))")
            check(priced && price.label.contains("5.99"), look, "the price is $5.99")
            sleep(2)
            shot(app, "store-\(look)-unlock-sheet")
            app.terminate()
        }
    }

    private func check(_ ok: Bool, _ look: String, _ what: String) {
        print("CHECK|store-\(look)|\(ok ? "pass" : "FAIL")|\(what)")
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let s = app.screenshot()
        let a = XCTAttachment(screenshot: s)
        a.name = name
        a.lifetime = .keepAlways
        add(a)
        if let dir = ProcessInfo.processInfo.environment["SHOTS_DIR"] {
            let url = URL(fileURLWithPath: dir, isDirectory: true)
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try? s.pngRepresentation.write(to: url.appendingPathComponent("\(name).png"))
        }
    }
}
