import XCTest

/// The show-stopper audit walk: a brand-new person, with everything as the App Store build shows it. Tips on, the
/// Reading bar allowed to hide, papers locked, poems on the real store. Run only by first-use-audit.yml.
/// A failed check is written down and the walk goes on. "MARK|" lines time the film for the motion strips.
final class FirstUseUITests: XCTestCase {
    private var app = XCUIApplication()
    private var cfg = ""

    override func setUp() { continueAfterFailure = true }

    private func open(_ extra: [String] = []) {
        app.terminate()
        app = XCUIApplication()
        app.launchArguments = ["-LNForceLocked", "YES", "-LNAppearance", "light"] + extra
        app.launch()
    }
    private func fresh() { open(["-LNInMemory", "YES", "-LNShowWelcome", "YES"]) }
    private func el(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
    private func check(_ ok: Bool, _ what: String) { print("CHECK|\(cfg)|\(ok ? "pass" : "FAIL")|\(what)") }
    private func note(_ what: String) { print("NOTE|\(cfg)|\(what)") }
    private func mark(_ name: String) { print("MARK|\(cfg)-\(name)|\(Date().timeIntervalSince1970)") }
    private func step(_ name: String) {
        let s = app.screenshot()
        guard let dir = ProcessInfo.processInfo.environment["SHOTS_DIR"] else { return }
        let url = URL(fileURLWithPath: dir, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try? s.pngRepresentation.write(to: url.appendingPathComponent("\(cfg)-\(name).png"))
    }
    @discardableResult private func tap(_ id: String, mark m: String? = nil) -> Bool {
        var e = el(id)
        if !e.waitForExistence(timeout: 6) { e = app.buttons[id].firstMatch }
        guard e.exists, e.isHittable else { check(false, "can tap \(id)"); return false }
        if let m { mark(m) }
        e.tap()
        return true
    }
    /// Waits for the keyboard and clears iOS's own one-time slide-to-type page, which covers it on a new simulator.
    private func keyboardReady() {
        _ = app.keyboards.firstMatch.waitForExistence(timeout: 8); sleep(2)
        let go = app.buttons["Continue"].firstMatch
        if go.exists { go.tap(); sleep(2) }
    }
    private func back() { app.navigationBars.buttons.element(boundBy: 0).tap(); sleep(1) }
    private func at(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate { app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
    private func bodyText() -> String { (el("poemBody").value as? String) ?? "" }
    private func visible() -> String {
        app.buttons.allElementsBoundByIndex.filter { $0.isHittable }.map(\.label).joined(separator: " / ")
    }

    /// Install, write a first poem by typing where the cursor is, title it, leave, come back, relaunch.
    func testA_FirstPoem() {
        cfg = "A"
        open()
        guard el("startWriting").waitForExistence(timeout: 20) else { check(false, "welcome"); step("00"); return }
        sleep(1); step("01-welcome")
        tap("startWriting", mark: "start-writing")
        check(app.keyboards.firstMatch.waitForExistence(timeout: 6), "the keyboard comes up on its own")
        sleep(1); step("02-blank-poem")
        app.typeText("The kettle starts before I do")
        sleep(1); step("03-first-line-typed")
        check(bodyText().contains("kettle"), "typing with no tap lands in the poem")
        app.typeText("\nand the window fogs from the inside out,\nholding the shape of the morning.\n\nNobody is up. The floor is cold,\nthe radio is a small green light.")
        sleep(1); step("04-poem-typed")
        // A person taps the title last.
        el("poemTitle").tap(); sleep(1)
        app.typeText("Kettle"); step("05-title-typed")
        app.typeText("\n"); sleep(1)
        check(!((el("poemTitle").value as? String) ?? "").contains("\n"), "Return leaves the title")
        tap("keyboardDone"); sleep(1); step("06-resting")
        mark("poem-to-list"); back(); sleep(1); step("07-list")
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Kettle'")).firstMatch
        check(card.waitForExistence(timeout: 5), "the poem is in the list")
        mark("card-to-poem"); card.tap(); sleep(2); step("08-reopened")
        back()
        open(); sleep(3); step("09-relaunched")
        check(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Kettle'")).firstMatch.exists, "the poem survives a relaunch")
    }

    /// The Press as a free person meets it, from a first poem to the share sheet and the purchase sheet.
    func testB_Press() {
        cfg = "B"
        fresh()
        tap("startWriting"); keyboardReady()
        app.typeText("The kettle starts before I do\nand the window fogs from the inside out,\nholding the shape of the morning.")
        tap("openPress", mark: "open-press"); sleep(2); step("01-press-opens")
        note("press buttons: " + visible())
        // Someone taps the page (the obvious thing) before holding it.
        el("pressPreview").tap(); sleep(2); step("02-tapped-the-page")
        note("after tapping the page: " + visible())
        if app.buttons["Close"].firstMatch.exists {
            app.buttons.matching(NSPredicate(format: "label == 'Close'")).allElementsBoundByIndex.last(where: { $0.isHittable })?.tap(); sleep(1)
        }
        mark("hold-to-press"); el("pressPreview").press(forDuration: 2.0); sleep(3); step("03-after-hold")
        note("after hold: " + String(visible().prefix(600)))
        let closes = app.buttons.matching(NSPredicate(format: "label == 'Close' OR identifier == 'header.closeButton'")).allElementsBoundByIndex
        if let c = closes.last(where: { $0.isHittable }) { c.tap() } else { at(0.5, 0.1).tap() }
        sleep(2); step("04-share-closed")
        check(el("pressShare").exists && el("pressShare").isHittable, "back on the Press after closing the share sheet")
        // Swipe the page: does it reach a locked paper without saying so?
        el("pressPreview").swipeLeft(); sleep(1); step("05-swiped-once")
        el("pressPreview").swipeLeft(); sleep(1); step("06-swiped-twice")
        note("share button on paper 3: " + el("pressShare").label)
        el("pressPreview").press(forDuration: 2.0); sleep(2); step("07-hold-on-locked-paper")
        note("hold on a locked paper: " + visible())
        if el("pressShare").exists, el("pressShare").isHittable { el("pressShare").tap(); sleep(3); step("08-unlock-sheet"); note("unlock: " + visible()) }
        if app.buttons["Not now"].exists { app.buttons["Not now"].firstMatch.tap(); sleep(1) }
        step("09-after-not-now")
        app.swipeUp(); sleep(1); step("10-press-lower")
        for f in ["Format: Square", "Format: Text"] where app.buttons[f].exists {
            if !app.buttons[f].isHittable { app.swipeDown() }
            app.buttons[f].tap(); sleep(1); app.swipeDown(); sleep(1)
            step("11-\(f.dropFirst(8))")
        }
        tap("closePress"); sleep(1); step("12-back-in-poem")
    }

    /// Reading with the bar hiding as it does for a real reader: is there a way out?
    func testC_Reading() {
        cfg = "C"
        fresh()
        tap("seeExample"); sleep(2); step("01-example")
        tap("openReading", mark: "open-reading"); sleep(1); step("02-reading-first")
        sleep(4); step("03-reading-after-4s")
        note("buttons after 4 s: " + visible())
        check(!el("closeReading").isHittable, "the bar has hidden (Close gone)")
        at(0.5, 0.25).press(forDuration: 0.05, thenDragTo: at(0.5, 0.8)); sleep(1); step("04-swiped-down")
        check(el("openReading").exists && el("openReading").isHittable, "swiping down closes Reading")
        at(0.02, 0.5).press(forDuration: 0.05, thenDragTo: at(0.8, 0.5)); sleep(1)
        check(el("openReading").exists && el("openReading").isHittable, "swiping from the edge closes Reading")
        at(0.4, 0.45).tap(); sleep(1); step("05-tapped-on-poem")
        check(el("closeReading").exists && el("closeReading").isHittable, "one tap on the poem's words brings Close back")
        sleep(3)
        at(0.5, 0.85).tap(); sleep(1); step("06-tapped-empty-space")
        check(el("closeReading").exists && el("closeReading").isHittable, "one tap on empty space brings Close back")
        if !el("closeReading").isHittable { at(0.5, 0.2).tap(); sleep(1) }
        if tap("readingMode") {
            sleep(4); step("07-line-by-line-after-4s")
            note("line by line after 4 s: " + visible())
            tap("readNext"); sleep(1); step("08-next-line")
        }
        at(0.8, 0.4).tap(); sleep(1)
        check(el("closeReading").exists && el("closeReading").isHittable, "line by line: a tap brings Close back")
        if el("closeReading").isHittable { el("closeReading").tap() }
        sleep(1); step("09-closed")
    }

    /// Setting a line aside and getting it back; drafts; what the words on the bars do for a new person.
    func testD_MarginAndVersions() {
        cfg = "D"
        fresh()
        tap("startWriting"); keyboardReady()
        app.typeText("The kettle starts before I do\nand the window fogs from the inside out,\nholding the shape of the morning.")
        tap("keyboardSetAside"); sleep(1); step("01-set-aside-keyboard-up")
        tap("keyboardDone"); sleep(1); step("02-set-aside-resting")
        if app.buttons["Put back"].firstMatch.exists { app.buttons["Put back"].firstMatch.tap(); sleep(1) }
        step("03-put-back")
        check(bodyText().contains("holding the shape"), "Put back returns the line")
        tap("openVersions"); sleep(1); step("04-versions-first-time"); back()
        tap("editorOptions"); sleep(1); step("05-craft-menu"); at(0.5, 0.3).tap(); sleep(1)
        el("poemBody").tap(); sleep(1); tap("keyboardWords"); sleep(3); step("06-rhymes")
    }

    /// The list a person lives in: day two, Today's line, filters, a notebook, let it rest.
    func testE_ListAndNotebooks() {
        cfg = "E"
        fresh()
        tap("startWriting"); keyboardReady()
        app.typeText("The kettle starts before I do\nand the window fogs")
        back(); sleep(1); step("01-list-untitled-poem")
        // Tapping the card of someone else's line, as a person who takes it for a poem would.
        el("morningLine").staticTexts.firstMatch.tap(); sleep(2); step("02-tapped-todays-line")
        if app.navigationBars.buttons.element(boundBy: 0).exists { back() }
        tap("Pressed"); sleep(1); step("03-pressed-empty")
        tap("Margin lines"); sleep(1); step("04-margin-lines-empty")
        tap("All"); sleep(1)
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Untitled'")).firstMatch
        card.press(forDuration: 1.3); sleep(1); step("05-hold-menu")
        if app.buttons["Let it rest"].exists { app.buttons["Let it rest"].tap(); sleep(2); step("06-resting"); sleep(8); step("07-resting-later")
            note("after resting: " + app.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " / ")) }
        tap("notebooksMenu", mark: "notebooks"); sleep(1); step("08-shelf")
        note("shelf: " + visible())
        if app.buttons["New notebook\u{2026}"].exists { app.buttons["New notebook\u{2026}"].firstMatch.tap(); sleep(2); step("09-new-notebook-sheet")
            app.typeText("Harbor"); tap("notebookDone"); sleep(2); step("10-notebook-made") }
        note("in the new notebook: " + app.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " / "))
    }

    /// A longer poem: the cursor stays in sight above the keyboard, and the Press copes.
    func testF_LongPoem() {
        cfg = "F"
        fresh()
        tap("startWriting"); keyboardReady()
        let t = Date()
        for i in 1...7 { app.typeText("Line \(i * 4 - 3) of a poem about the harbor\nwhere boats lean on their reflections\nand gulls rehearse the same three notes\nthe whole way out to evening\n\n") }
        note("typing 7 stanzas took \(Int(Date().timeIntervalSince(t))) s")
        app.typeText("last words here"); sleep(1); step("01-typing-at-the-end")
        app.swipeDown(); sleep(1); step("02-scrolled-up"); note("scrolled: " + visible())
        if el("keyboardDone").exists, el("keyboardDone").isHittable { el("keyboardDone").tap(); sleep(1) }
        app.swipeUp(); sleep(1); step("03-scrolled-down-bar"); note("bar after scrolling down: " + visible())
        tap("openPress"); sleep(2); step("04-press-long")
        if app.buttons["Format: Story"].exists { app.buttons["Format: Story"].tap(); sleep(1); step("05-press-long-story") }
    }

    // MARK: Second pass: the exact edges of what the first pass found

    /// Reading, one tap at a time: where does a tap bring Close back, and what else does?
    func testG_ReadingExits() {
        cfg = "G"
        fresh()
        tap("seeExample"); sleep(2); tap("openReading"); sleep(6)
        for (name, x, y) in [("on a word", 0.35, 0.41), ("on a word again", 0.35, 0.41), ("beside a line", 0.92, 0.41),
                             ("blank below the poem", 0.5, 0.72), ("blank above the poem", 0.5, 0.2),
                             ("just above Listen", 0.5, 0.86), ("beside Listen", 0.15, 0.92)] {
            if el("closeReading").isHittable { sleep(6) }
            check(!el("closeReading").isHittable, "Close is hidden before the tap \(name)")
            at(x, y).tap()
            var back = false
            for _ in 0..<4 { usleep(400_000); if el("closeReading").isHittable { back = true; break } }
            check(back, "a tap \(name) brings Close back")
            step("tap-" + name.replacingOccurrences(of: " ", with: "-"))
        }
        if el("closeReading").isHittable { sleep(6) }
        tap("listen"); sleep(1); check(el("closeReading").isHittable, "Listen brings Close back"); step("listen")
        if el("readingMode").isHittable {
            el("readingMode").tap(); sleep(6); step("line-by-line-hidden")
            at(0.8, 0.4).tap(); sleep(1); check(el("closeReading").isHittable, "line by line: a tap brings Close back")
        }
    }

    /// Rhymes from the keyboard bar with only a cursor, and what it takes to see the words.
    func testH_Rhymes() {
        cfg = "H"
        fresh()
        tap("startWriting"); keyboardReady()
        app.typeText("The kettle starts before the light"); sleep(1); keyboardReady()
        tap("keyboardWords"); sleep(6); step("01-rhymes-cursor-only")
        check(!app.keyboards.firstMatch.isHittable, "the keyboard gives way to the rhymes")
        note("on screen: " + visible())
        if app.buttons["night"].exists { check(app.buttons["night"].isHittable, "a rhyme can be tapped") }
        let grab = at(0.5, 0.5); grab.press(forDuration: 0.1, thenDragTo: at(0.5, 0.05)); sleep(2); step("02-pulled-up")
        if el("keyboardDone").exists, el("keyboardDone").isHittable { el("keyboardDone").tap(); sleep(2) }
        step("03-after-done"); note("after Done: " + visible())
    }

    /// Going back into a resting poem: a tap in it places a cursor and never puts the first line at risk.
    func testI_TapBackIn() {
        cfg = "I"
        for (name, x, y) in [("below the poem", 0.5, 0.6), ("end of the last line", 0.7, 0.29), ("a middle word", 0.4, 0.25)] {
            fresh()
            tap("startWriting"); keyboardReady()
            app.typeText("The kettle starts before I do\nand the window fogs from the inside,\nholding the shape of morning.")
            tap("keyboardDone"); sleep(1)
            at(x, y).tap(); sleep(2); step(name.replacingOccurrences(of: " ", with: "-"))
            app.typeText("X"); sleep(1)
            let t = bodyText()
            check(t.contains("kettle starts") && t.contains("window") && t.contains("shape"), "tap \(name), then type: no line is lost")
            note("tap \(name): " + t.replacingOccurrences(of: "\n", with: " | "))
        }
    }

    /// The first tap in a newly opened Reading, in different places, and whether it only comes late.
    func testJ_FirstTapInReading() {
        cfg = "J"
        for (name, x, y) in [("on a word", 0.35, 0.41), ("on blank space", 0.5, 0.72)] {
            fresh()
            tap("seeExample"); sleep(2); tap("openReading"); sleep(6)
            check(!el("closeReading").isHittable, "Close has hidden (\(name))")
            at(x, y).tap(); sleep(1)
            var seen = -1
            for i in 0..<8 { if el("closeReading").isHittable { seen = i; break }; usleep(250_000) }
            check(seen >= 0, "the first tap \(name) brings Close back")
            if seen < 0 { sleep(3); at(x, y).tap(); sleep(1); check(el("closeReading").isHittable, "the second tap \(name) brings Close back") }
        }
    }
}
