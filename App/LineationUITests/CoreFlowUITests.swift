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
                               "-LNSkipPressSetup", "YES", "-LNKeepChrome", "YES"] + extra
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

    /// Notebooks, display options, scansion, a form guide and the word strip.
    private func craft(_ appearance: String) {
        let app = launch(appearance)
        let example = element(app, "seeExample")
        XCTAssertTrue(example.waitForExistence(timeout: 10))
        example.tap()
        XCTAssertTrue(element(app, "poemTitle").waitForExistence(timeout: 10))

        let view = element(app, "editorView")
        view.tap()
        app.buttons["Rhyme letters"].tap()
        view.tap()
        app.buttons["Sound patterns"].tap()
        sleep(1)
        shot(app, "\(appearance)-20-rhymes-and-sound")

        let options = element(app, "editorOptions")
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
        field.tap()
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

    /// UX-5: the gutter key shows once, clears on Got it, and stays gone.
    func testGutterTipShowsOnce() {
        let app = launch("light", extra: ["-LNResetTips", "YES"])
        let example = element(app, "seeExample")
        XCTAssertTrue(example.waitForExistence(timeout: 10))
        example.tap()
        let gotIt = element(app, "tipGotIt")
        XCTAssertTrue(gotIt.waitForExistence(timeout: 10), "The gutter tip should appear the first time numbers show")
        shot(app, "light-32-gutter-tip")
        gotIt.tap()
        sleep(1)
        XCTAssertFalse(gotIt.exists, "Got it should clear the tip")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Low Tide'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.tap()
        XCTAssertTrue(element(app, "poemTitle").waitForExistence(timeout: 10))
        sleep(1)
        XCTAssertFalse(element(app, "tipGotIt").exists, "The tip should stay gone")
    }

    /// UX-2: How Lineation works opens from Settings and lists the hidden tools.
    func testHowItWorksFromSettings() {
        let app = launch("light", extra: ["-LNHideTips", "YES"])
        XCTAssertTrue(element(app, "seeExample").waitForExistence(timeout: 10))
        element(app, "seeExample").tap()
        XCTAssertTrue(element(app, "poemTitle").waitForExistence(timeout: 10))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Settings"].tap()
        let how = element(app, "howItWorks")
        XCTAssertTrue(how.waitForExistence(timeout: 10))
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
        app.buttons["Line by line"].tap()
        let next = element(app, "readNext")
        XCTAssertTrue(next.waitForExistence(timeout: 5), "Line by line should offer Next line")
        next.tap()
        next.tap()
        sleep(1)
        shot(app, "light-42-reading-line-by-line")
        app.buttons["Whole poem"].tap()
        element(app, "closeReading").tap()
        XCTAssertTrue(element(app, "poemTitle").waitForExistence(timeout: 5))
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
        field.tap()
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
        // Editing it later shows its name, and Cancel leaves it as it was.
        menu.tap()
        app.buttons["Edit this notebook\u{2026}"].tap()
        let name = element(app, "notebookName")
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(name.value as? String, "Harbor", "Edit should show the notebook's name")
        app.buttons["Cancel"].tap()
        sleep(1)
        XCTAssertTrue(app.staticTexts["Poems written by the water"].exists, "Cancel in Edit should keep the notebook")
    }

    /// Wastebasket: delete moves a poem out with Undo; Undo brings it back; Restore works from Settings.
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
        app.buttons["Settings"].tap()
        let basket = element(app, "wastebasket")
        XCTAssertTrue(basket.waitForExistence(timeout: 10))
        basket.tap()
        let restore = app.buttons["Restore Low Tide"]
        XCTAssertTrue(restore.waitForExistence(timeout: 5), "The deleted poem should wait in the wastebasket")
        shot(app, "light-51-wastebasket")
        restore.tap()
        sleep(1)
        XCTAssertFalse(app.buttons["Restore Low Tide"].exists)
    }

    /// Morning line: shown at the top of All poems; Begin a poem from it opens a poem with the line in its margin.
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
        XCTAssertTrue(app.buttons["Put back"].waitForExistence(timeout: 10), "The line should wait in the new poem's margin")
        shot(app, "light-53-begin-from-line")
        element(app, "poemTitle").tap()
        app.typeText("Answer")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Margin lines"].tap()
        sleep(1)
        XCTAssertTrue(app.buttons["Start a new poem with this line"].waitForExistence(timeout: 5), "Margin lines should list the margin line")
        shot(app, "light-54-kept-lines")
    }

    /// The Press opens straight on the page (no setup sheet), with the handle beside it; the page opens full size.
    func testPressOpensOnThePage() {
        let app = XCUIApplication()
        app.launchArguments = ["-LNInMemory", "YES", "-LNAppearance", "light", "-LNShowWelcome", "YES",
                               "-LNHideTips", "YES", "-LNResetPressSetup", "YES"]
        app.launch()
        XCTAssertTrue(element(app, "seeExample").waitForExistence(timeout: 10))
        element(app, "seeExample").tap()
        element(app, "openPress").tap()
        XCTAssertTrue(element(app, "pressHandle").waitForExistence(timeout: 10), "The Press should open on the page, handle beside it")
        XCTAssertFalse(element(app, "startPressing").exists, "There should be no setup sheet")
        XCTAssertTrue(element(app, "pressCopy").exists, "Copy should sit beside Share")
        shot(app, "light-55-press-page")
        element(app, "pressPreview").tap()
        XCTAssertTrue(element(app, "closeZoom").waitForExistence(timeout: 5), "Tapping the page should show it full size")
        shot(app, "light-56-press-full-size")
        element(app, "closeZoom").tap()
    }

    /// Diagnosis for the gutter gestures (off by default): with each variant, a tap in the poem after editing
    /// the title should focus the poem. Expected failures are allowed so the build stays green; the log says
    /// which variants pass ("GUTTER|variant|pass" or "|fail").
    private func gutterVariant(_ name: String, _ args: [String]) {
        let app = launch("light", extra: ["-LNHideTips", "YES"] + args)
        XCTAssertTrue(element(app, "startWriting").waitForExistence(timeout: 10))
        element(app, "startWriting").tap()
        let title = element(app, "poemTitle")
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        title.tap()
        title.typeText("Low Tide")
        let body = element(app, "poemBody")
        body.tap()
        sleep(1)
        // What the test sees: how many elements carry the poem's id, where it is, and what has focus.
        let matches = app.descendants(matching: .any).matching(identifier: "poemBody")
        let holder = app.descendants(matching: .any).matching(NSPredicate(format: "hasKeyboardFocus == true")).firstMatch
        let focusedID = holder.exists ? "\(holder.identifier)/\(holder.elementType.rawValue)" : "none"
        let focused = focusedID.hasPrefix("poemBody")
        print("GUTTER|\(name)|\(focused ? "pass" : "fail")|matches=\(matches.count)|frame=\(body.frame)|hittable=\(body.isHittable)|focus=\(focusedID)")
        if focused { body.typeText("The harbor empties") }
        app.terminate()
    }

    func testGutterVariants() {
        gutterVariant("none", [])
        gutterVariant("strips-and-gestures", ["-gutterGestures", "YES"])
        gutterVariant("strips-only", ["-LNGutterStripsOnly", "YES"])
        gutterVariant("light-touch", ["-LNGutterLightTouch", "YES"])
        gutterVariant("delegate-no-views", ["-LNGutterDelegate", "YES"])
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
        app.buttons["Move line down"].tap()
        sleep(1)
        let text = (body.value as? String) ?? ""
        XCTAssertTrue(text.hasPrefix("second line"), "Move line down should swap the first two lines, got: \(text)")
        shot(app, "light-58-line-moved")
    }

    /// Your year in poems opens from Settings.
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
        app.buttons["Settings"].tap()
        let year = element(app, "yearInPoems")
        XCTAssertTrue(year.waitForExistence(timeout: 10))
        year.tap()
        XCTAssertTrue(element(app, "saveAnthology").waitForExistence(timeout: 5), "This year's poem should make a book")
        shot(app, "light-57-year-in-poems")
    }
}

