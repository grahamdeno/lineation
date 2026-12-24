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

    private func launch(_ appearance: String, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-LNInMemory", "YES", "-LNAppearance", appearance, "-LNShowWelcome", "YES",
                               "-LNSkipPressSetup", "YES"] + extra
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
        body.typeText("\n\n")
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

    /// Notebooks, display options, scansion, a form guide and the word strip.
    private func craft(_ appearance: String) {
        let app = launch(appearance)
        let example = element(app, "seeExample")
        XCTAssertTrue(example.waitForExistence(timeout: 10))
        example.tap()
        XCTAssertTrue(element(app, "poemTitle").waitForExistence(timeout: 10))

        let options = element(app, "editorOptions")
        options.tap()
        app.buttons["Rhyme letters"].tap()
        options.tap()
        app.buttons["Sound patterns"].tap()
        sleep(1)
        shot(app, "\(appearance)-20-rhymes-and-sound")

        options.tap()
        app.buttons["Scansion"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 10))
        shot(app, "\(appearance)-21-scansion")
        app.buttons["Done"].tap()

        options.tap()
        app.buttons["Form"].tap()
        app.buttons["Sonnet"].tap()
        sleep(1)
        shot(app, "\(appearance)-22-form-bar")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sonnet'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 10))
        shot(app, "\(appearance)-23-form-guide")
        app.buttons["Done"].tap()

        // Double-tapping a word selects it; Words then shows rhymes for that word.
        element(app, "poemBody").doubleTap()
        sleep(1)
        shot(app, "\(appearance)-23b-word-selected")
        element(app, "keyboardWords").tap()
        XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout: 10))
        sleep(2)
        shot(app, "\(appearance)-24-words")
        app.buttons["Close"].tap()
        element(app, "keyboardDone").tap()

        element(app, "openPress").tap()
        XCTAssertTrue(element(app, "closePress").waitForExistence(timeout: 10))
        app.swipeUp()
        shot(app, "\(appearance)-25-press-styles-fonts")
        element(app, "closePress").tap()

        app.navigationBars.buttons.element(boundBy: 0).tap()
        let menu = element(app, "notebooksMenu")
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        menu.tap()
        app.buttons["New notebook\u{2026}"].tap()
        let field = element(app, "notebookName")
        XCTAssertTrue(field.waitForExistence(timeout: 5), "New notebook should open its sheet")
        // The sheet focuses the name itself; tap again only if the keyboard hasn't come up.
        if !app.keyboards.firstMatch.waitForExistence(timeout: 3) { field.tap() }
        _ = app.keyboards.firstMatch.waitForExistence(timeout: 3)
        field.typeText("Summer poems")
        element(app, "notebookDone").tap()
        sleep(1)
        shot(app, "\(appearance)-26-new-notebook")
        menu.tap()
        shot(app, "\(appearance)-27-notebooks-menu")
        app.buttons["All poems"].tap()
        sleep(1)
        shot(app, "\(appearance)-28-all-poems")
    }

    /// The journey at the largest accessibility text size: nothing should clip or become unreachable.
    func testLargestTextSize() {
        let app = launch("light", extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        let start = element(app, "startWriting")
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        shot(app, "xl-01-welcome")
        start.tap()
        let title = element(app, "poemTitle")
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        title.tap()
        title.typeText("Low Tide")
        let body = element(app, "poemBody")
        body.tap()
        body.typeText("The harbor empties like a held breath,\nboats leaning on their own reflections")
        shot(app, "xl-02-editor-typing")
        element(app, "keyboardDone").tap()
        sleep(1)
        shot(app, "xl-03-editor-resting")
        element(app, "openPress").tap()
        let close = element(app, "closePress")
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        shot(app, "xl-04-press")
        app.swipeUp()
        shot(app, "xl-05-press-lower")
        app.swipeUp()
        shot(app, "xl-06-press-bottom")
        close.tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(element(app, "newPoem").waitForExistence(timeout: 10))
        shot(app, "xl-07-notebook")
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 10))
        shot(app, "xl-08-settings")
        app.swipeUp()
        shot(app, "xl-09-settings-lower")
    }

    func testCraftLight() { craft("light") }
    func testCraftDark() { craft("dark") }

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

    /// UX-1 and J2: a new poem opens with the cursor on the first line (most poems are titled last),
    /// and Return in the title goes back to the poem.
    func testNewPoemOpensReadyToType() {
        let app = launch("light", extra: ["-LNHideTips", "YES"])
        let start = element(app, "startWriting")
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        start.tap()
        XCTAssertTrue(element(app, "poemTitle").waitForExistence(timeout: 10))
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "A new poem should open with the keyboard up")
        shot(app, "light-30-new-poem-ready")
        app.typeText("The harbor empties")
        let body = (element(app, "poemBody").value as? String) ?? ""
        XCTAssertTrue(body.contains("The harbor empties"), "Typing in a new poem should go into its first line")
        element(app, "poemTitle").tap()
        app.typeText("Low Tide\n")
        app.typeText(" slowly")
        let titleElement = element(app, "poemTitle")
        let title = (titleElement.value as? String).flatMap { $0.isEmpty ? nil : $0 } ?? titleElement.label
        XCTAssertEqual(title, "Low Tide", "Return in the title should move to the poem")
        XCTAssertTrue(((element(app, "poemBody").value as? String) ?? "").contains("slowly"), "Typing after Return should go into the poem")
        shot(app, "light-31-title-then-poem")
    }

    /// UX-5: the gutter key shows once, in place, goes after the first edit, and stays gone.
    func testGutterTipShowsOnce() {
        let app = launch("light", extra: ["-LNResetTips", "YES"])
        let example = element(app, "seeExample")
        XCTAssertTrue(example.waitForExistence(timeout: 10))
        example.tap()
        let labels = element(app, "gutterLabels")
        XCTAssertTrue(labels.waitForExistence(timeout: 10), "The gutter key should appear the first time numbers show")
        shot(app, "light-32-gutter-tip")
        let body = element(app, "poemBody")
        body.tap()
        body.typeText(" ")
        sleep(1)
        XCTAssertFalse(labels.exists, "The first edit should clear the key")
        element(app, "keyboardDone").tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Low Tide'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.tap()
        XCTAssertTrue(element(app, "poemTitle").waitForExistence(timeout: 10))
        sleep(1)
        XCTAssertFalse(element(app, "gutterLabels").exists, "The key should stay gone")
    }

    /// UX-2: How Lineation works opens from Settings and lists the hidden tools.
    func testHowItWorksFromSettings() {
        let app = launch("light", extra: ["-LNHideTips", "YES"])
        XCTAssertTrue(element(app, "seeExample").waitForExistence(timeout: 10))
        element(app, "seeExample").tap()
        XCTAssertTrue(element(app, "poemTitle").waitForExistence(timeout: 10))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Settings"].tap()
        // How Lineation works is in About, at the end of Settings.
        let how = element(app, "howItWorks")
        var tries = 0
        while !how.waitForExistence(timeout: 2) && tries < 4 { app.swipeUp(); tries += 1 }
        XCTAssertTrue(how.exists)
        how.tap()
        let first = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Lines and stanzas'")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 5), "How it works should list the tools")
        shot(app, "light-33-how-it-works")
        app.swipeUp()
        shot(app, "light-34-how-it-works-lower")
    }

    /// Quick capture: a shortcut opens a new poem with the line in it, skipping the welcome, cursor in the poem.
    func testQuickCaptureOpensNewPoem() {
        let app = launch("light", extra: ["-LNHideTips", "YES", "-LNSimulateCapture", "A line arrives on the stairs"])
        let body = element(app, "poemBody")
        XCTAssertTrue(body.waitForExistence(timeout: 10), "Quick capture should open the editor")
        XCTAssertFalse(element(app, "startWriting").exists, "Quick capture should skip the welcome")
        XCTAssertTrue(((body.value as? String) ?? "").contains("A line arrives on the stairs"))
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "The cursor should be in the poem")
        shot(app, "light-40-quick-capture")
    }

    /// The reading view: whole poem, then line by line with words for every step.
    func testReadingView() {
        let app = launch("light", extra: ["-LNHideTips", "YES"])
        XCTAssertTrue(element(app, "seeExample").waitForExistence(timeout: 10))
        element(app, "seeExample").tap()
        let read = element(app, "openReading")
        XCTAssertTrue(read.waitForExistence(timeout: 10))
        read.tap()
        XCTAssertTrue(element(app, "closeReading").waitForExistence(timeout: 10), "Read should open the reading view")
        sleep(1)
        shot(app, "light-41-reading-whole")
        element(app, "readingMode").tap()
        let next = element(app, "readNext")
        XCTAssertTrue(next.waitForExistence(timeout: 5), "Line by line should offer Next line")
        next.tap()
        next.tap()
        sleep(1)
        shot(app, "light-42-reading-line-by-line")
        element(app, "readingMode").tap()
        element(app, "closeReading").tap()
        XCTAssertTrue(element(app, "poemTitle").waitForExistence(timeout: 5))
    }

    /// Reading always shows its way out, however long the reader stays and whatever they tap.
    func testReadingKeepsItsWayOut() {
        let app = launch("light")
        XCTAssertTrue(element(app, "seeExample").waitForExistence(timeout: 10))
        element(app, "seeExample").tap()
        XCTAssertTrue(element(app, "openReading").waitForExistence(timeout: 10))
        element(app, "openReading").tap()
        let close = element(app, "closeReading")
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        sleep(6)
        XCTAssertTrue(close.isHittable, "Close should stay on screen while reading")
        shot(app, "light-42b-reading-after-6s")
        element(app, "readingMode").tap()
        sleep(6)
        XCTAssertTrue(close.isHittable, "Close should stay on screen line by line")
        // The way of reading is remembered between launches: leave it as it was for the other tests.
        element(app, "readingMode").tap()
        close.tap()
        XCTAssertTrue(element(app, "openPress").waitForExistence(timeout: 5), "Close should return to the poem")
    }

    /// Rhymes, from the keyboard bar with only a cursor in the line: the words can be seen and tapped, another word
    /// in the poem can be looked up while the sheet is open, and the keyboard comes back after.
    func testRhymesAreNotBehindTheKeyboard() {
        let app = launch("light")
        XCTAssertTrue(element(app, "startWriting").waitForExistence(timeout: 10))
        element(app, "startWriting").tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 10))
        // iOS's own one-time slide-to-type page can cover the keyboard on a new simulator.
        if app.buttons["Continue"].waitForExistence(timeout: 2) { app.buttons["Continue"].tap() }
        app.typeText("The kettle sings\nbefore the light")
        if app.buttons["Continue"].waitForExistence(timeout: 2) { app.buttons["Continue"].tap() }
        element(app, "keyboardWords").tap()
        let first = app.buttons.matching(NSPredicate(format: "label ENDSWITH 'ight' AND label != 'light'")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 15), "light should list its rhymes")
        sleep(1)
        shot(app, "light-24b-rhymes-from-cursor")
        XCTAssertFalse(element(app, "keyboardWords").exists, "The keyboard bar should step aside for the rhymes")
        XCTAssertFalse(keyboard.exists && keyboard.isHittable, "The keyboard should step aside for the rhymes")
        XCTAssertTrue(first.isHittable, "The rhymes should be on screen, not behind the keyboard")
        // Another word in the poem: the sheet follows, and the keyboard stays away.
        XCTAssertTrue(app.navigationBars["light"].exists, "The sheet should open on the word at the cursor")
        // "kettle", in the first line: the poem's words start just under the title and its count.
        print("NOTE|poemBody \(element(app, "poemBody").frame) of \(app.frame)")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.22, dy: 0.222)).tap()
        sleep(1)
        shot(app, "light-24c-rhymes-after-tapping-kettle")
        XCTAssertTrue(app.navigationBars["light"].waitForNonExistence(timeout: 6), "The sheet should follow a tap on another word")
        sleep(1)
        XCTAssertFalse(element(app, "keyboardWords").exists, "The keyboard should stay away while the sheet is open")
        app.buttons["Close"].firstMatch.tap()
        XCTAssertTrue(element(app, "keyboardWords").waitForExistence(timeout: 5), "The keyboard should come back after the rhymes")
        shot(app, "light-24d-after-rhymes")
    }

    /// Notebook covers: a description and a color, shown at the top of the notebook.
    func testNotebookCover() {
        let app = launch("light", extra: ["-LNHideTips", "YES"])
        XCTAssertTrue(element(app, "seeExample").waitForExistence(timeout: 10))
        element(app, "seeExample").tap()
        XCTAssertTrue(element(app, "poemTitle").waitForExistence(timeout: 10))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let menu = element(app, "notebooksMenu")
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        menu.tap()
        app.buttons["New notebook\u{2026}"].tap()
        let field = element(app, "notebookName")
        XCTAssertTrue(field.waitForExistence(timeout: 5), "New notebook should open its sheet")
        // The sheet focuses the name itself; tap again only if the keyboard hasn't come up.
        if !app.keyboards.firstMatch.waitForExistence(timeout: 3) { field.tap() }
        _ = app.keyboards.firstMatch.waitForExistence(timeout: 3)
        field.typeText("Harbor")
        let blurb = element(app, "notebookBlurb")
        XCTAssertTrue(blurb.waitForExistence(timeout: 5), "New notebook should show the description field")
        blurb.tap()
        blurb.typeText("Poems written by the water")
        app.buttons["Moss cover"].tap()
        shot(app, "light-43-edit-notebook")
        element(app, "notebookDone").tap()
        sleep(1)
        XCTAssertTrue(app.staticTexts["Poems written by the water"].waitForExistence(timeout: 5), "The description should show under the name")
        shot(app, "light-44-notebook-cover")
        // Editing it later (Edit beside its description) shows its name, and Cancel leaves it as it was.
        element(app, "editNotebook").tap()
        let name = element(app, "notebookName")
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(name.value as? String, "Harbor", "Edit should show the notebook's name")
        app.buttons["Cancel"].tap()
        sleep(1)
        XCTAssertTrue(app.staticTexts["Poems written by the water"].exists, "Cancel in Edit should keep the notebook")
    }

    /// Wastebasket: delete moves a poem out with Undo; Undo brings it back; Restore works from the Notebooks menu.
    func testDeleteUndoAndRestore() {
        let app = launch("light", extra: ["-LNHideTips", "YES"])
        XCTAssertTrue(element(app, "seeExample").waitForExistence(timeout: 10))
        element(app, "seeExample").tap()
        XCTAssertTrue(element(app, "poemTitle").waitForExistence(timeout: 10))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Low Tide'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.swipeLeft()
        app.buttons["Delete"].firstMatch.tap()
        let undo = element(app, "toastAction")
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "Deleting should offer Undo")
        shot(app, "light-50-deleted-with-undo")
        undo.tap()
        XCTAssertTrue(card.waitForExistence(timeout: 5), "Undo should bring the poem back")
        card.swipeLeft()
        app.buttons["Delete"].firstMatch.tap()
        sleep(1)
        // The Wastebasket lives in the Notebooks menu (build 1014).
        element(app, "notebooksMenu").tap()
        let basket = app.buttons["Wastebasket"]
        XCTAssertTrue(basket.waitForExistence(timeout: 10))
        basket.tap()
        let restore = app.buttons["Restore Low Tide"]
        XCTAssertTrue(restore.waitForExistence(timeout: 5), "The deleted poem should wait in the wastebasket")
        shot(app, "light-51-wastebasket")
        restore.tap()
        sleep(1)
        XCTAssertFalse(app.buttons["Restore Low Tide"].exists)
    }

    /// Today's line: shown at the top of All poems; starting from it puts the line above the poem as an epigraph.
    func testMorningLineAndKeptLines() {
        let app = launch("light", extra: ["-LNHideTips", "YES"])
        XCTAssertTrue(element(app, "seeExample").waitForExistence(timeout: 10))
        element(app, "seeExample").tap()
        XCTAssertTrue(element(app, "poemTitle").waitForExistence(timeout: 10))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let begin = element(app, "beginFromLine")
        XCTAssertTrue(begin.waitForExistence(timeout: 10), "The morning line should be at the top of All poems")
        shot(app, "light-52-morning-line")
        element(app, "anotherLine").tap()
        begin.tap()
        // Today's line sits above the new poem as an epigraph, never in its Margin.
        XCTAssertTrue(element(app, "epigraph").waitForExistence(timeout: 10), "The line should sit above the new poem")
        XCTAssertFalse(app.buttons["Put back"].exists, "Today's line should not be in the Margin")
        shot(app, "light-53-begin-from-line")
        // A line of the writer's own, set aside, waits in Margin lines.
        let body = element(app, "poemBody")
        body.tap()
        body.typeText("a line I am not sure of")
        element(app, "keyboardSetAside").tap()
        XCTAssertTrue(app.buttons["Put back"].waitForExistence(timeout: 5), "Set aside should put the line in the Margin")
        element(app, "keyboardDone").tap()
        element(app, "poemTitle").tap()
        app.typeText("Answer")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Margin lines"].tap()
        sleep(1)
        XCTAssertTrue(app.buttons["Start a new poem with this line"].waitForExistence(timeout: 5), "Margin lines should list the margin line")
        shot(app, "light-54-kept-lines")
    }

    /// The Press opens straight on the page (no setup sheet), with no handle; the page opens full size.
    func testPressOpensOnThePage() {
        let app = XCUIApplication()
        app.launchArguments = ["-LNInMemory", "YES", "-LNAppearance", "light", "-LNShowWelcome", "YES",
                               "-LNHideTips", "YES", "-LNResetPressSetup", "YES"]
        app.launch()
        XCTAssertTrue(element(app, "seeExample").waitForExistence(timeout: 10))
        element(app, "seeExample").tap()
        element(app, "openPress").tap()
        XCTAssertTrue(element(app, "pressPreview").waitForExistence(timeout: 10), "The Press should open on the page")
        XCTAssertFalse(element(app, "pressHandle").exists, "There is no handle: holding the page presses it")
        XCTAssertFalse(element(app, "startPressing").exists, "There should be no setup sheet")
        XCTAssertTrue(element(app, "pressCopy").exists, "Copy should sit beside Share")
        shot(app, "light-55-press-page")
        element(app, "pressPreview").tap()
        XCTAssertTrue(element(app, "closeZoom").waitForExistence(timeout: 5), "Tapping the page should show it full size")
        shot(app, "light-56-press-full-size")
        element(app, "closeZoom").tap()
    }

    /// With the lock on, the app opens on the lock page (Face ID can't run in the simulator, so it stays there).
    func testLockCoversThePoems() {
        let app = launch("light", extra: ["-LNHideTips", "YES", "-lockEnabled", "YES"])
        XCTAssertTrue(element(app, "unlockButton").waitForExistence(timeout: 10), "The lock page should show")
        XCTAssertFalse(element(app, "startWriting").isHittable, "Nothing under the lock should be reachable")
        shot(app, "light-59-locked")
    }

    /// Tapping a line number selects that line (gutter gestures on the text view).
    func testTapALineNumberSelectsTheLine() {
        let app = launch("light", extra: ["-LNHideTips", "YES", "-numberEveryLine", "YES"])
        XCTAssertTrue(element(app, "seeExample").waitForExistence(timeout: 10))
        element(app, "seeExample").tap()
        let body = element(app, "poemBody")
        XCTAssertTrue(body.waitForExistence(timeout: 10))
        let before = (body.value as? String) ?? ""
        let firstLine = before.components(separatedBy: "\n").first ?? ""
        body.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.04)).tap()
        sleep(1)
        // The whole first line is selected, so one letter replaces it.
        app.typeText("x")
        let after = (body.value as? String) ?? ""
        XCTAssertFalse(after.contains(firstLine), "Tapping line 1's number should select the line; got: \(after.prefix(60))")
        shot(app, "light-60-line-selected")
    }

    /// A titled poem's title can be edited: tapping it focuses the field.
    func testEditAnExistingTitle() {
        let app = launch("light", extra: ["-LNHideTips", "YES"])
        XCTAssertTrue(element(app, "seeExample").waitForExistence(timeout: 10))
        element(app, "seeExample").tap()
        let title = element(app, "poemTitle")
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        title.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "Tapping the title should bring up the keyboard")
        app.typeText("Again ")
        // The cursor lands where the title was tapped; what matters is that the title took the typing.
        let value = (title.value as? String) ?? ""
        XCTAssertTrue(value.contains("Again") && value.contains("Low Tide"), "The title should take the typing, got: \(value)")
    }

    /// Moving a line down is one step, and the More menu offers it by name.
    func testMoveLineFromTheKeyboardBar() {
        let app = launch("light", extra: ["-LNHideTips", "YES"])
        XCTAssertTrue(element(app, "startWriting").waitForExistence(timeout: 10))
        element(app, "startWriting").tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        app.typeText("first line\nsecond line")
        // Put the cursor on the first line, then move it down.
        let body = element(app, "poemBody")
        body.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.02)).tap()
        element(app, "keyboardMore").tap()
        app.buttons["Move down"].tap()
        sleep(1)
        let text = (body.value as? String) ?? ""
        XCTAssertTrue(text.hasPrefix("second line"), "Move line down should swap the first two lines, got: \(text)")
        shot(app, "light-58-line-moved")
    }

    /// The Year in Lines opens from the Notebooks menu.
    func testYearInPoems() {
        let app = launch("light", extra: ["-LNHideTips", "YES"])
        XCTAssertTrue(element(app, "startWriting").waitForExistence(timeout: 10))
        element(app, "startWriting").tap()
        let title = element(app, "poemTitle")
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        title.tap()
        title.typeText("First Snow")
        let body = element(app, "poemBody")
        body.tap()
        body.typeText("The yard forgets its edges")
        element(app, "keyboardDone").tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        element(app, "notebooksMenu").tap()
        let year = app.buttons["The Year in Lines"]
        XCTAssertTrue(year.waitForExistence(timeout: 10))
        year.tap()
        XCTAssertTrue(element(app, "saveAnthology").waitForExistence(timeout: 5), "This year's poem should make a book")
        shot(app, "light-57-year-in-poems")
    }
}

