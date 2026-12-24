import XCTest

/// First-use show-stopper walk. Each journey is its own test so one failure does not skip the rest.
/// Launch arguments: only `-LNForceLocked YES`. Tips and reading chrome stay as a new writer sees them.
/// Poems stay on disk so leaving, closing, and coming back are real.
final class FirstUseAuditUITests: XCTestCase {
    private var app = XCUIApplication()
    private var stepIndex = 0
    private var journey = "00"

    override func setUp() {
        continueAfterFailure = true
        stepIndex = 0
        app = XCUIApplication()
    }

    override func tearDown() {
        app.terminate()
        super.tearDown()
    }

    // MARK: Journeys

    /// 1. First launch to a first finished poem, with a title.
    func test01_firstLaunchToFinishedPoem() {
        journey = "01"
        launchFresh()
        shot("first_launch")
        noteWelcome()

        if el("startWriting").waitForExistence(timeout: 8) {
            tapVisible("startWriting", name: "Start writing")
        } else if el("newPoem").waitForExistence(timeout: 3) {
            record("Welcome was not shown; used New poem instead")
            tapVisible("newPoem", name: "New poem")
        } else {
            record("Could not find Start writing or New poem on first launch")
            shot("no_way_in")
            return
        }

        guard el("poemTitle").waitForExistence(timeout: 10) else {
            record("Editor did not open after starting a poem")
            shot("editor_missing")
            return
        }
        shot("editor_opened")
        if el("gutterLabels").exists { shot("gutter_tip") }

        writeLines([
            "The kettle ticks itself to sleep,",
            "rain writes a quieter line.",
        ])
        shot("after_typing_lines")

        addTitle("Night Kitchen")
        shot("after_typing_title")

        dismissKeyboard()
        shot("finished_poem")

        let title = titleText()
        let body = bodyText()
        if !title.contains("Night Kitchen") {
            record("Finished poem title was '\(title)', expected Night Kitchen")
        }
        if !body.contains("The kettle ticks itself to sleep") {
            record("Finished poem body did not keep the lines that were typed")
        }
        leavePoem()
        closeNotebooksIfOpen()
        shot("notebook_after_first_poem")
        if !poemCard("Night Kitchen").waitForExistence(timeout: 6) {
            record("Finished poem was not on the notebook list")
        }
    }

    /// 2. Leaving the poem, closing the app, and finding the poem again.
    func test02_leaveCloseAndFindPoem() {
        journey = "02"
        launchFresh()
        shot("first_launch")
        startWritingPoem(title: "Harbor Lamp", lines: [
            "The lamp keeps one gold square",
            "on the wet boards.",
        ])
        shot("poem_written")
        leavePoem()
        closeNotebooksIfOpen()
        shot("left_the_poem")
        if !poemCard("Harbor Lamp").waitForExistence(timeout: 6) {
            record("Poem was not on the list after leaving it")
        }

        app.terminate()
        shot("after_terminate_before_relaunch")
        launchKeepingData()
        shot("after_relaunch")

        if el("startWriting").exists {
            record("Welcome appeared again after the first poem was saved")
        }
        if el("poemTitle").waitForExistence(timeout: 4) {
            shot("reopened_inside_poem")
            record("App reopened inside the poem rather than the notebook list")
            leavePoem()
            shot("left_resumed_poem")
        }

        let card = poemCard("Harbor Lamp")
        if card.waitForExistence(timeout: 8) {
            shot("found_poem_on_list")
            card.tap()
            shot("reopened_poem")
            if !bodyText().contains("The lamp keeps one gold square") {
                record("Reopened poem did not keep its lines")
            }
            if !titleText().contains("Harbor Lamp") {
                record("Reopened poem did not keep its title")
            }
        } else {
            record("Could not find Harbor Lamp after closing and reopening the app")
            shot("poem_missing_after_relaunch")
        }
    }

    /// 3. Turning a poem into an image and sharing it.
    func test03_pressAndShareImage() {
        journey = "03"
        launchFresh()
        shot("first_launch")
        startWritingPoem(title: "Blue Cup", lines: [
            "The blue cup holds the morning",
            "and a ring of light.",
        ])
        dismissKeyboard()
        shot("ready_to_press")
        reopenIfNeeded("Blue Cup")

        guard tapIfPresent("openPress", timeout: 6) else {
            record("Press was not available on a finished poem")
            shot("press_missing")
            return
        }
        guard el("closePress").waitForExistence(timeout: 10) else {
            record("Press did not open")
            shot("press_did_not_open")
            return
        }
        shot("press_opened")
        if app.staticTexts["Hold the page to press it"].exists {
            shot("hold_to_press_hint")
        }

        // A first-time writer is likely to try Share, the named action, before holding the page.
        if tapIfPresent("pressShare", timeout: 4) {
            shot("after_share_tap")
            dismissShareSheet()
            shot("after_share_sheet")
        } else {
            record("Share was not available on the Press for a free paper")
            shot("share_missing")
        }

        if el("pressPreview").exists {
            el("pressPreview").press(forDuration: 1.6)
            sleep(1)
            shot("after_holding_page")
            dismissShareSheet()
            shot("after_hold_share")
        }

        if tapIfPresent("closePress", timeout: 4) {
            shot("left_press")
        } else {
            record("Could not close the Press")
            shot("could_not_close_press")
        }
    }

    /// 4. Reaching a paid paper, and backing out of the purchase.
    func test04_paidPaperAndBackOut() {
        journey = "04"
        launchFresh()
        shot("first_launch")
        startWritingPoem(title: "Locked Paper", lines: [
            "Four more papers wait behind a lock.",
            "Plum and Plain stay free.",
        ])
        dismissKeyboard()
        shot("ready_to_press")
        reopenIfNeeded("Locked Paper")

        guard tapIfPresent("openPress", timeout: 6), el("closePress").waitForExistence(timeout: 10) else {
            record("Could not open the Press to look for a paid paper")
            shot("press_missing")
            return
        }
        shot("press_opened")

        if app.staticTexts["All papers are unlocked in this development build."].exists {
            record("Press said papers are unlocked in this development build, even with LNForceLocked")
            shot("dev_unlock_banner")
        }

        let letterpress = app.buttons["Letterpress, part of the unlock"]
        let letterpressFree = app.buttons["Letterpress"]
        if letterpress.waitForExistence(timeout: 4) {
            letterpress.tap()
            shot("letterpress_locked")
        } else if letterpressFree.waitForExistence(timeout: 2) {
            letterpressFree.tap()
            shot("letterpress_tapped")
            record("Letterpress did not say it was part of the unlock")
        } else if tapIfPresent("morePapers", timeout: 3) {
            shot("more_papers")
            if app.buttons["Sea, part of the unlock"].waitForExistence(timeout: 3) {
                app.buttons["Sea, part of the unlock"].tap()
                shot("sea_locked")
            } else {
                record("Could not find a locked paper on the Press")
                shot("no_locked_paper")
            }
        } else {
            record("Could not reach a paid paper from the Press")
            shot("paid_paper_unreachable")
        }

        let unlockShare = app.buttons["Unlock all papers"]
        if unlockShare.waitForExistence(timeout: 4) {
            shot("unlock_all_papers_button")
            unlockShare.tap()
        } else if app.buttons["Share"].exists {
            record("A paid paper still offered Share instead of Unlock all papers")
            shot("paid_paper_still_share")
        }

        let notNow = app.buttons["Not now"]
        if notNow.waitForExistence(timeout: 8) {
            shot("unlock_sheet")
            if app.staticTexts["The App Store can’t be reached right now. Plum and Plain work in every format."].exists
                || app.staticTexts["The App Store can't be reached right now. Plum and Plain work in every format."].exists {
                record("Unlock sheet said the App Store can't be reached")
            }
            let price = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Unlock for'")).firstMatch
            if price.waitForExistence(timeout: 8) {
                shot("unlock_sheet_priced")
                price.tap()
                sleep(2)
                shot("after_unlock_for_price")
                dismissSystemPurchase()
                shot("after_backing_out_of_store")
            } else {
                record("Unlock sheet had no priced Unlock button")
            }
            if notNow.exists {
                notNow.tap()
                shot("backed_out_with_not_now")
            } else if app.buttons["Not now"].waitForExistence(timeout: 3) {
                app.buttons["Not now"].tap()
                shot("backed_out_with_not_now")
            } else {
                // Sheet may already have closed after cancelling the store.
                shot("after_purchase_cancel")
            }
        } else {
            record("Unlock sheet did not appear")
            shot("unlock_sheet_missing")
        }

        if el("closePress").waitForExistence(timeout: 5) {
            el("closePress").tap()
            shot("left_press_still_locked")
        }
        if app.staticTexts["All papers are unlocked in this development build."].exists {
            record("Papers unlocked after backing out")
        }
    }

    /// 5. Reading a poem full screen, and getting out again.
    func test05_readFullScreenAndLeave() {
        journey = "05"
        launchFresh()
        shot("first_launch")
        startWritingPoem(title: "Open Window", lines: [
            "The curtain lifts and settles.",
            "A bird rearranges the quiet.",
        ])
        dismissKeyboard()
        shot("ready_to_read")
        reopenIfNeeded("Open Window")

        guard tapIfPresent("openReading", timeout: 6) else {
            record("Read was not available")
            shot("read_missing")
            return
        }
        shot("reading_opened")
        if !el("closeReading").waitForExistence(timeout: 6) {
            record("Close was not visible when reading opened")
        }

        // Chrome hides after two seconds unless VoiceOver or LNKeepChrome is on.
        sleep(3)
        shot("reading_after_chrome_hides")
        if el("closeReading").exists && el("closeReading").isHittable {
            record("Close stayed visible after the reading chrome wait")
        } else {
            // A first-time reader has to guess that a tap brings Close back.
            app.tap()
            sleep(1)
            shot("reading_after_tap_for_chrome")
        }

        if tapIfPresent("closeReading", timeout: 5) {
            shot("left_reading")
        } else {
            record("Could not find Close after reading full screen")
            shot("stuck_in_reading")
            app.swipeDown()
            sleep(1)
            shot("after_swipe_down_from_reading")
            if el("closeReading").exists { el("closeReading").tap() }
        }

        if !el("poemTitle").waitForExistence(timeout: 6) {
            record("Did not return to the poem after leaving reading")
            shot("not_back_in_editor")
        } else {
            shot("back_in_editor")
        }
    }

    /// 6. Setting a line aside, and getting it back.
    func test06_setLineAsideAndPutBack() {
        journey = "06"
        launchFresh()
        shot("first_launch")
        startWritingPoem(title: "Two Thoughts", lines: [
            "Keep this line.",
            "Set this line aside.",
            "Keep this one too.",
        ])
        shot("poem_before_set_aside")

        // Put the cursor on the middle line.
        let body = el("poemBody")
        if body.exists {
            body.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.18)).tap()
            sleep(1)
            shot("cursor_on_a_line")
        }

        if tapIfPresent("keyboardSetAside", timeout: 5) {
            sleep(1)
            shot("after_set_aside")
        } else {
            record("Set aside was not on the keyboard bar")
            shot("set_aside_missing")
            return
        }

        if app.staticTexts["Not sure about a line? Set it aside instead: it waits in the Margin."].exists
            || el("marginTip").exists {
            shot("margin_tip")
        }

        let putBack = app.buttons["Put back"]
        if putBack.waitForExistence(timeout: 5) {
            shot("margin_with_put_back")
            putBack.tap()
            sleep(1)
            shot("after_put_back")
        } else {
            record("Put back was not visible after setting a line aside")
            shot("put_back_missing")
            if tapIfPresent("keyboardMargin", timeout: 3) {
                shot("opened_margin_from_keyboard")
            }
            if app.buttons["Put back"].waitForExistence(timeout: 3) {
                app.buttons["Put back"].tap()
                shot("put_back_after_opening_margin")
            } else {
                record("Could not get the set-aside line back")
            }
        }

        dismissKeyboard()
        shot("poem_after_put_back")
        if !bodyText().contains("Set this line aside") {
            record("The set-aside line was not back in the poem")
        }
    }

    /// 7. Finding and restoring an earlier draft.
    func test07_findAndRestoreEarlierDraft() {
        journey = "07"
        launchFresh()
        shot("first_launch")
        startWritingPoem(title: "First Draft", lines: [
            "This is the first draft line.",
        ])
        dismissKeyboard()
        shot("first_draft")
        leavePoem()
        shot("left_first_draft")
        closeNotebooksIfOpen()

        let card = poemCard("First Draft")
        guard card.waitForExistence(timeout: 6) else {
            record("Could not reopen the poem to make a second draft")
            shot("poem_missing")
            return
        }
        card.tap()
        guard el("poemBody").waitForExistence(timeout: 8) else {
            record("Editor did not reopen")
            return
        }
        shot("reopened_for_second_draft")
        el("poemBody").tap()
        el("poemBody").typeText("\nThis line belongs to the second draft.")
        dismissKeyboard()
        shot("second_draft")
        leavePoem()
        shot("left_second_draft")
        closeNotebooksIfOpen()

        guard poemCard("First Draft").waitForExistence(timeout: 6) else {
            record("Poem missing after the second draft")
            return
        }
        poemCard("First Draft").tap()
        shot("reopened_to_find_versions")

        if tapIfPresent("openVersions", timeout: 6) {
            shot("versions_opened")
        } else if app.buttons["Versions"].waitForExistence(timeout: 3) {
            app.buttons["Versions"].tap()
            shot("versions_opened")
        } else {
            record("Versions was not reachable")
            shot("versions_missing")
            return
        }

        if app.staticTexts["No versions yet. Versions save as you write, and when you leave a poem."].exists {
            record("Versions said there were no versions after leaving twice")
            shot("no_versions")
            return
        }

        let slider = app.sliders.firstMatch
        if slider.waitForExistence(timeout: 4) {
            slider.adjust(toNormalizedSliderPosition: 0)
            sleep(1)
            shot("earlier_draft_selected")
        } else {
            record("No version slider; maybe only one version was kept")
            shot("no_version_slider")
        }

        if tapIfPresent("restoreVersion", timeout: 5) {
            sleep(1)
            shot("after_restore")
        } else {
            record("Restore this version was not available")
            shot("restore_missing")
        }

        app.navigationBars.buttons.element(boundBy: 0).tap()
        sleep(1)
        shot("back_in_poem_after_restore")
        let body = bodyText()
        if body.contains("This line belongs to the second draft.") {
            record("Restoring the earlier draft left the second-draft line in the poem")
        }
        if !body.contains("This is the first draft line.") {
            record("Restored poem did not contain the first draft line")
        }
    }

    /// 8. Making a notebook and putting a poem in it.
    func test08_makeNotebookAndPutPoemInIt() {
        journey = "08"
        launchFresh()
        shot("first_launch")
        startWritingPoem(title: "Kitchen Notes", lines: [
            "Salt on the sill.",
            "A spoon cooling.",
        ])
        dismissKeyboard()
        leavePoem()
        shot("poem_on_all_poems")
        closeNotebooksIfOpen()

        guard tapIfPresent("notebooksMenu", timeout: 6) else {
            record("Notebooks was not reachable")
            shot("notebooks_missing")
            return
        }
        shot("notebooks_shelf")

        let newNotebook = el("shelfNewNotebook")
        if newNotebook.waitForExistence(timeout: 5) {
            newNotebook.tap()
        } else if app.buttons["New notebook…"].waitForExistence(timeout: 3) {
            app.buttons["New notebook…"].tap()
        } else {
            record("New notebook was not on the shelf")
            shot("new_notebook_missing")
            return
        }

        let field = el("notebookName")
        guard field.waitForExistence(timeout: 6) else {
            record("New notebook sheet did not open")
            shot("notebook_sheet_missing")
            return
        }
        shot("new_notebook_sheet")
        if !app.keyboards.firstMatch.waitForExistence(timeout: 3) { field.tap() }
        field.typeText("Evenings")
        shot("notebook_named")
        guard tapIfPresent("notebookDone", timeout: 4) else {
            record("Could not finish making the notebook")
            shot("notebook_done_missing")
            return
        }
        sleep(1)
        shot("notebook_created")

        // Creating a notebook opens it. The earlier poem is still in All poems until it is moved.
        if tapIfPresent("notebooksMenu", timeout: 5) {
            shot("shelf_after_create")
            if app.buttons["All poems"].waitForExistence(timeout: 4) {
                app.buttons["All poems"].tap()
                sleep(1)
                shot("back_to_all_poems")
            } else {
                app.buttons["Close"].tap()
            }
        }

        let poem = poemCard("Kitchen Notes")
        guard poem.waitForExistence(timeout: 6) else {
            record("Kitchen Notes was not in All poems after making a notebook")
            shot("poem_missing_after_notebook")
            return
        }
        poem.tap()
        guard el("poemTitle").waitForExistence(timeout: 8) else { return }
        shot("poem_opened_to_move")

        if tapIfPresent("poemNotebook", timeout: 5) {
            shot("notebook_picker")
            if app.buttons["Evenings"].waitForExistence(timeout: 4) {
                app.buttons["Evenings"].tap()
                shot("poem_moved_to_evenings")
            } else {
                record("Evenings was not in the poem's notebook picker")
                shot("evenings_missing_in_picker")
            }
        } else {
            record("Poem had no notebook control after a notebook was made")
            shot("poem_notebook_missing")
        }

        leavePoem()
        closeNotebooksIfOpen()
        shot("after_moving_poem")
        if tapIfPresent("notebooksMenu", timeout: 5) {
            shot("shelf_to_open_evenings")
            if app.buttons["Evenings"].waitForExistence(timeout: 4) {
                app.buttons["Evenings"].tap()
                sleep(1)
                shot("evenings_notebook")
                if !poemCard("Kitchen Notes").waitForExistence(timeout: 5) {
                    record("Kitchen Notes was not in the Evenings notebook")
                    shot("poem_not_in_notebook")
                }
            } else {
                record("Evenings notebook was not on the shelf")
            }
        }
    }

    /// 9. A long poem of 40 lines or more.
    func test09_longPoemFortyLines() {
        journey = "09"
        launchFresh()
        shot("first_launch")
        if el("startWriting").waitForExistence(timeout: 8) {
            tapVisible("startWriting", name: "Start writing")
        } else if el("newPoem").waitForExistence(timeout: 4) {
            tapVisible("newPoem", name: "New poem")
        }
        guard el("poemBody").waitForExistence(timeout: 10) else {
            record("Editor did not open for the long poem")
            shot("editor_missing")
            return
        }
        shot("editor_opened")

        var lines: [String] = []
        for i in 1...42 {
            lines.append("Line \(i) keeps walking toward the last light.")
        }
        writeLines(lines)
        shot("after_forty_two_lines")
        addTitle("Forty Two Lines")
        dismissKeyboard()
        shot("long_poem_resting")

        let body = el("poemBody")
        if body.exists {
            body.swipeUp()
            shot("long_poem_scrolled")
            body.swipeUp()
            shot("long_poem_scrolled_further")
            body.swipeDown()
            shot("long_poem_scrolled_back")
        }

        let text = bodyText()
        let lineCount = text.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.count
        print("AUDIT|09|line_count|\(lineCount)")
        if lineCount < 40 {
            record("Long poem had \(lineCount) lines after typing 42")
        }

        if tapIfPresent("openPress", timeout: 6), el("closePress").waitForExistence(timeout: 10) {
            shot("long_poem_press")
            app.swipeUp()
            shot("long_poem_press_lower")
            if app.staticTexts["Too long for one image. Use PDF page, or select lines first."].exists {
                shot("long_poem_too_long_for_image")
            }
            if app.buttons["Use PDF page"].exists {
                shot("long_poem_pdf_offer")
            }
            el("closePress").tap()
            shot("left_long_poem_press")
        } else {
            record("Could not open the Press for the long poem")
            shot("long_poem_press_missing")
        }

        leavePoem()
        closeNotebooksIfOpen()
        shot("long_poem_on_list")
        if !poemCard("Forty Two Lines").waitForExistence(timeout: 6) {
            record("Long poem was not on the notebook list")
        }
    }

    // MARK: Launch and writing

    private func launchFresh() {
        app = XCUIApplication()
        app.launchArguments = ["-LNForceLocked", "YES"]
        app.launch()
        _ = app.wait(for: .runningForeground, timeout: 10)
        sleep(1)
    }

    private func launchKeepingData() {
        app = XCUIApplication()
        app.launchArguments = ["-LNForceLocked", "YES"]
        app.launch()
        _ = app.wait(for: .runningForeground, timeout: 10)
        sleep(1)
    }

    private func noteWelcome() {
        if el("startWriting").exists {
            print("AUDIT|\(journey)|welcome|shown")
        } else {
            print("AUDIT|\(journey)|welcome|not_shown")
        }
        if app.staticTexts["A notebook for poems."].exists {
            print("AUDIT|\(journey)|welcome_copy|A notebook for poems.")
        }
    }

    private func startWritingPoem(title: String, lines: [String]) {
        shot("before_start")
        if el("startWriting").waitForExistence(timeout: 8) {
            tapVisible("startWriting", name: "Start writing")
        } else if el("newPoem").waitForExistence(timeout: 5) {
            tapVisible("newPoem", name: "New poem")
        } else {
            record("No Start writing or New poem")
            shot("no_start")
            return
        }
        guard el("poemTitle").waitForExistence(timeout: 10) else {
            record("Editor did not open")
            shot("editor_missing")
            return
        }
        shot("editor_opened")
        if el("gutterLabels").exists { shot("gutter_tip") }
        writeLines(lines)
        addTitle(title)
    }

    private func writeLines(_ lines: [String]) {
        let body = el("poemBody")
        guard body.waitForExistence(timeout: 6) else {
            record("Poem body was not found")
            return
        }
        if !app.keyboards.firstMatch.exists { body.tap() }
        _ = app.keyboards.firstMatch.waitForExistence(timeout: 4)
        for (i, line) in lines.enumerated() {
            body.typeText(i == lines.count - 1 ? line : line + "\n")
        }
    }

    private func addTitle(_ title: String) {
        let field = el("poemTitle")
        guard field.waitForExistence(timeout: 4) else {
            record("Title field missing")
            return
        }
        field.tap()
        _ = app.keyboards.firstMatch.waitForExistence(timeout: 3)
        field.typeText(title)
    }

    /// The title field has no Done key. A swipe down leaves the poem, so never swipe to hide the keyboard.
    private func dismissKeyboard() {
        if tapIfPresent("keyboardDone", timeout: 2) {
            sleep(1)
            return
        }
        guard app.keyboards.firstMatch.exists else { return }
        // Return in the title moves to the poem, where Done is on the keyboard bar.
        if el("poemTitle").exists {
            el("poemTitle").tap()
            app.typeText("\n")
            sleep(1)
        }
        if tapIfPresent("keyboardDone", timeout: 3) {
            sleep(1)
            return
        }
        if el("poemBody").exists {
            el("poemBody").tap()
            sleep(1)
            _ = tapIfPresent("keyboardDone", timeout: 3)
            sleep(1)
        }
    }

    private func reopenIfNeeded(_ title: String) {
        if el("poemTitle").exists { return }
        closeNotebooksIfOpen()
        let card = poemCard(title)
        if card.waitForExistence(timeout: 5) {
            shot("reopening_poem_for_next_step")
            card.tap()
            _ = el("poemTitle").waitForExistence(timeout: 8)
            shot("poem_reopened")
        }
    }

    private func closeNotebooksIfOpen() {
        if app.navigationBars["Notebooks"].exists || app.buttons["Close"].exists && el("shelfNewNotebook").exists {
            if app.buttons["Close"].exists {
                app.buttons["Close"].tap()
                sleep(1)
            }
        }
    }

    private func leavePoem() {
        dismissKeyboard()
        shot("before_leaving_poem")
        // Already on the list: do not tap Notebooks, which is the first bar button there.
        if el("newPoem").exists && !el("poemTitle").exists {
            return
        }
        let back = app.navigationBars.buttons.element(boundBy: 0)
        if back.waitForExistence(timeout: 4), el("poemTitle").exists {
            back.tap()
            sleep(1)
        } else if el("poemTitle").exists {
            record("No back button to leave the poem")
            shot("no_back_button")
        }
    }

    // MARK: Share and purchase

    private func dismissShareSheet() {
        let close = app.buttons["Close"]
        if close.waitForExistence(timeout: 6) {
            shot("share_sheet")
            close.tap()
            sleep(1)
            return
        }
        if app.otherElements["ActivityListView"].waitForExistence(timeout: 2)
            || app.navigationBars["UIActivityContentView"].exists {
            shot("share_sheet")
            app.swipeDown()
            sleep(1)
            return
        }
        // Share may not have opened; record what is on screen.
        shot("share_sheet_not_found")
    }

    private func dismissSystemPurchase() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for name in ["Cancel", "Not Now", "Close"] {
            if app.buttons[name].waitForExistence(timeout: 2) {
                app.buttons[name].tap()
                return
            }
            if springboard.buttons[name].exists {
                springboard.buttons[name].tap()
                return
            }
        }
        if app.sheets.firstMatch.exists {
            app.swipeDown()
        }
    }

    // MARK: Queries

    private func el(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func poemCard(_ title: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    private func titleText() -> String {
        let field = el("poemTitle")
        let value = (field.value as? String) ?? ""
        if !value.isEmpty && value != "Add a title" && value != "Title" { return value }
        return field.label
    }

    private func bodyText() -> String {
        (el("poemBody").value as? String) ?? ""
    }

    @discardableResult
    private func tapIfPresent(_ id: String, timeout: TimeInterval) -> Bool {
        let e = el(id)
        guard e.waitForExistence(timeout: timeout) else { return false }
        if e.isHittable {
            e.tap()
        } else {
            e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
        return true
    }

    private func tapVisible(_ id: String, name: String) {
        shot("before_tap_\(name.replacingOccurrences(of: " ", with: "_"))")
        _ = tapIfPresent(id, timeout: 6)
        sleep(1)
        shot("after_tap_\(name.replacingOccurrences(of: " ", with: "_"))")
    }

    private func shot(_ name: String) {
        stepIndex += 1
        let label = String(format: "%@_%02d_%@", journey, stepIndex, name)
        let s = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: s)
        attachment.name = label
        attachment.lifetime = .keepAlways
        add(attachment)
        if let dir = ProcessInfo.processInfo.environment["SHOTS_DIR"] {
            let url = URL(fileURLWithPath: dir, isDirectory: true)
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try? s.pngRepresentation.write(to: url.appendingPathComponent("\(label).png"))
        }
        print("SHOT|\(label)")
    }

    private func record(_ message: String) {
        print("AUDIT|\(journey)|ISSUE|\(message)")
        XCTContext.runActivity(named: "ISSUE: \(message)") { _ in }
        shot("issue")
    }
}
