import XCTest

/// Raw footage for the website's short videos (epic: show Lineation working on its website). Each test is
/// recorded on its own by the film job in build.yml, which also writes the MARK times below to cuts.txt so
/// the editor knows where each moment starts. Paced slowly on purpose. Uploads nothing.
/// Only the sample poem "Low Tide" (written for Lineation) appears.
final class FilmUITests: XCTestCase {
    private var app = XCUIApplication()
    private var started = Date()
    private var filmName = ""

    private let title = "Low Tide"
    private let lines = ["The harbor empties like a held breath,",
                         "boats leaning on their own reflections,",
                         "gulls rehearsing the same three notes.",
                         "",
                         "I came down to the water to be told",
                         "nothing, and the water told me",
                         "nothing, slowly, the whole way out."]

    override func setUp() {
        continueAfterFailure = true
    }

    // MARK: The four films

    /// 1. Write a poem, and every draft is kept.
    func testFilm1WriteAndKeep() {
        begin("1-write", welcome: true)
        mark("welcome")
        pause(3)
        tap("startWriting")
        guard el("poemTitle").waitForExistence(timeout: 8) else { return }
        mark("typing")
        el("poemTitle").tap()
        typeSlowly(title + "\n", el("poemTitle"))
        for line in lines.prefix(3) { typeSlowly(line + "\n", el("poemBody")); pause(0.6) }
        tap("keyboardDone")
        pause(2)
        mark("second-draft")
        // A second draft: leave the poem (a version is kept), come back, change a word.
        back()
        pause(1)
        card(title).tap()
        guard el("poemBody").waitForExistence(timeout: 5) else { return }
        el("poemBody").coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.95)).tap()
        typeSlowly("\n" + lines[4], el("poemBody"))
        tap("keyboardDone")
        pause(1.5)
        back()
        pause(1)
        card(title).tap()
        mark("versions")
        if el("openVersions").waitForExistence(timeout: 5) { tap("openVersions") }
        pause(2)
        let slider = app.sliders.firstMatch
        if slider.waitForExistence(timeout: 3) {
            slider.adjust(toNormalizedSliderPosition: 0); pause(2.5)
            slider.adjust(toNormalizedSliderPosition: 1); pause(2)
        }
        shot("site-versions")
        mark("end")
    }

    /// 2. Read it, or listen to it.
    func testFilm2ReadAndListen() {
        begin("2-read")
        writeWholePoem()
        mark("poem")
        pause(2)
        shot("site-editor")
        mark("reading")
        tap("openReading")
        guard el("closeReading").waitForExistence(timeout: 5) else { return }
        pause(3)
        shot("site-reading")
        mark("line-by-line")
        if el("readingMode").waitForExistence(timeout: 3) { tap("readingMode"); pause(1.5) }
        for _ in 0..<4 { if el("readNext").exists { tap("readNext"); pause(1.6) } }
        mark("listen")
        if el("readingMode").exists { tap("readingMode"); pause(1) }
        if el("listen").waitForExistence(timeout: 3) { tap("listen"); pause(8); tap("listen") }
        mark("end")
    }

    /// 3. Press a page.
    func testFilm3Press() {
        begin("3-press")
        writeWholePoem()
        mark("press")
        tap("openPress")
        guard el("pressPreview").waitForExistence(timeout: 5) else { return }
        pause(2.5)
        shot("site-press")
        mark("papers")
        el("pressPreview").swipeLeft(); pause(1.8)
        el("pressPreview").swipeLeft(); pause(1.8)
        el("pressPreview").swipeRight(); pause(1.8)
        el("pressPreview").swipeRight(); pause(1.5)
        mark("hold-to-press")
        el("pressPreview").press(forDuration: 3.5)
        pause(2.5)
        shot("site-pressed")
        mark("end")
    }

    /// 4. It stays on your phone.
    func testFilm4Private() {
        begin("4-private")
        writeWholePoem()
        back()
        pause(1.5)
        shot("site-notebook")
        mark("settings")
        app.buttons["Settings"].firstMatch.tap()
        pause(2.5)
        shot("site-settings")
        mark("privacy")
        app.swipeUp()
        pause(3)
        mark("export")
        app.swipeDown()
        pause(1)
        if el("exportPage").waitForExistence(timeout: 3) { tap("exportPage"); pause(3) }
        mark("end")
    }

    // MARK: Helpers

    private func begin(_ film: String, welcome: Bool = false) {
        filmName = film
        app = XCUIApplication()
        app.launchArguments = ["-LNInMemory", "YES", "-LNHideTips", "YES", "-LNSkipPressSetup", "YES",
                               "-LNKeepChrome", "YES", "-LNAppearance", "light"]
            + (welcome ? ["-LNShowWelcome", "YES"] : [])
        app.launch()
        started = Date()
        print("FILM|\(filmName)|launched")
    }

    /// A moment worth keeping, in seconds from launch (the recording starts a little before launch).
    private func mark(_ moment: String) {
        print("MARK|\(filmName)|\(moment)|\(String(format: "%.1f", Date().timeIntervalSince(started)))")
    }

    private func writeWholePoem() {
        if el("startWriting").waitForExistence(timeout: 3) { tap("startWriting") } else if app.buttons["newPoem"].waitForExistence(timeout: 5) { tap("newPoem") }
        guard el("poemTitle").waitForExistence(timeout: 8) else { return }
        el("poemTitle").tap()
        el("poemTitle").typeText(title + "\n")
        el("poemBody").typeText(lines.joined(separator: "\n"))
        tap("keyboardDone")
        pause(1)
    }

    private func typeSlowly(_ text: String, _ field: XCUIElement) {
        // Word by word, so the film reads as writing rather than pasting.
        let words = text.split(separator: " ", omittingEmptySubsequences: false)
        for (i, w) in words.enumerated() {
            field.typeText(String(w) + (i < words.count - 1 ? " " : ""))
            Thread.sleep(forTimeInterval: 0.18)
        }
    }

    private func el(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func card(_ t: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", t)).firstMatch
    }

    private func tap(_ id: String) {
        let e = el(id)
        if e.waitForExistence(timeout: 5) { e.tap() } else { print("CHECK|film-\(filmName)|FAIL|\(id) exists") }
    }

    private func back() {
        let b = app.navigationBars.buttons.element(boundBy: 0)
        if b.waitForExistence(timeout: 5) { b.tap() }
    }

    private func pause(_ s: Double) { Thread.sleep(forTimeInterval: s) }

    private func shot(_ n: String) {
        let s = app.screenshot()
        let a = XCTAttachment(screenshot: s)
        a.name = n
        a.lifetime = .keepAlways
        add(a)
        if let dir = ProcessInfo.processInfo.environment["SHOTS_DIR"] {
            let url = URL(fileURLWithPath: dir, isDirectory: true)
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try? s.pngRepresentation.write(to: url.appendingPathComponent("\(n).png"))
        }
    }
}
