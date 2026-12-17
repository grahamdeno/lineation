import XCTest

/// The UI/UX audit walk (playbook standards/ux-audit.md). Run by the ux-audit workflow, never on every PR.
/// Every step leaves a picture; every main screen gets Apple's accessibility audit, a tap-target check and a copy
/// check. A failed check is written down and the walk goes on. Results are printed as lines starting with
/// "AUDIT|", "TARGET|", "COPY|", "CHECK|" and "TIME|" so they can be read from the log.
final class AuditUITests: XCTestCase {
    private var cfg = "light"
    private var app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = true
    }

    // MARK: Configs

    /// default-light: every journey.
    func testAuditDefaultLight() {
        cfg = "default-light"
        firstRunAndCoreLoop(["-LNAppearance", "light"])
        removeAndCreate(["-LNAppearance", "light"])
        settingsAndHelp(["-LNAppearance", "light"])
        emptyStates(["-LNAppearance", "light"])
        freeVersusPaid(["-LNAppearance", "light"])
        heavyData(["-LNAppearance", "light"])
        formsAndCraft(["-LNAppearance", "light"])
        readingAndCapture(["-LNAppearance", "light"])
    }

    /// journey: one writer's whole life with the app, on the real (not in-memory) store, so leaving, coming
    /// back and relaunching are tested for real. Create, read, update, delete, move, restore, press, export,
    /// search, settings, background and foreground, and a cold relaunch.
    func testUserJourney() {
        cfg = "journey"
        let persist = ["-LNAppearance", "light", "-LNHideTips", "YES", "-LNSkipPressSetup", "YES", "-LNKeepChrome", "YES"]
        func open(_ extra: [String] = []) {
            app.terminate()
            app = XCUIApplication()
            app.launchArguments = persist + extra
            app.launch()
        }
        func card(_ title: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        }

        // 1. First launch, first poem.
        open(["-LNShowWelcome", "YES"])
        guard wait("startWriting", "U1 welcome on first launch") else { return }
        step("U01-welcome")
        tap("startWriting", "Start writing")
        guard wait("poemTitle", "U1 editor opens") else { return }
        check(app.keyboards.firstMatch.waitForExistence(timeout: 4), "U1 the keyboard is up on a new poem")
        // The title has to hold the keyboard before typing: a slow runner can still be settling focus.
        let title = el("poemTitle")
        for _ in 0..<3 {
            title.tap()
            if (title.value(forKey: "hasKeyboardFocus") as? Bool) == true { break }
            sleep(1)
        }
        title.typeText("Low Tide\n")
        let body = el("poemBody")
        body.typeText("The harbor empties like a held breath,\nboats leaning on their own reflections,\n\nI came down to the water")
        step("U02-first-poem-typing")
        tap("keyboardDone", "Done")
        sleep(1)
        step("U03-first-poem-resting")

        // 2. Leave the app mid-poem and come back: the poem is still there, as typed.
        XCUIDevice.shared.press(.home)
        sleep(3)
        app.activate()
        sleep(2)
        check(el("poemBody").waitForExistence(timeout: 5), "U2 back in the app, the poem is still open")
        check(((el("poemBody").value as? String) ?? "").contains("came down to the water"), "U2 the text survived leaving the app")
        step("U04-back-from-background")

        // 3. Close the app completely and open it again: the poem was saved.
        open()
        sleep(2)
        let poemRow = card("Low Tide")
        if !poemRow.waitForExistence(timeout: 6) {
            // Reopened within five minutes it may go straight back into the poem.
            if el("poemTitle").exists { back() }
        }
        check(card("Low Tide").waitForExistence(timeout: 6), "U3 after a cold relaunch the poem is in the list")
        step("U05-after-relaunch")

        // 4. Update: add a line, leave, come back: an earlier version is kept.
        card("Low Tide").tap()
        guard wait("poemBody", "U4 poem opens") else { return }
        // Tap well inside the text, away from the line numbers (a tap there selects the whole line).
        el("poemBody").coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.95)).tap()
        el("poemBody").typeText("\nto be told nothing")
        check(((el("poemBody").value as? String) ?? "").contains("held breath"), "U4 adding a line keeps the first line")
        tap("keyboardDone", "Done")
        back()
        card("Low Tide").tap()
        guard wait("openVersions", "U4 Versions is there") else { return }
        tap("openVersions", "Versions")
        sleep(1)
        step("U06-versions-after-edit")
        // Restore shows only once the slider is on an earlier version.
        let slider = app.sliders.firstMatch
        if slider.waitForExistence(timeout: 3) {
            slider.adjust(toNormalizedSliderPosition: 0)
            sleep(1)
            if wait("restoreVersion", "U4 an earlier version can be restored", timeout: 3) {
                tap("restoreVersion", "Restore")
                check(el("toastAction").waitForExistence(timeout: 4), "U4 restoring offers Undo")
                step("U07-restored-with-undo")
                tap("toastAction", "Undo")
            }
        } else {
            check(false, "U4 a second version exists after leaving the app and editing")
        }
        back()

        // 5. Read it, line by line and whole.
        tap("openReading", "Read")
        guard wait("closeReading", "U5 Reading opens") else { return }
        step("U08-reading")
        if el("readingMode").waitForExistence(timeout: 3) { el("readingMode").tap(); sleep(1) }
        if el("readNext").exists { el("readNext").tap(); sleep(1) }
        step("U09-reading-line-by-line")
        tap("closeReading", "Close Reading")

        // 6. Press it and share.
        tap("openPress", "Press")
        if wait("pressPreview", "U6 Press opens") {
            el("pressPreview").press(forDuration: 3.5)
            sleep(2)
            step("U10-after-press")
            dismissShareSheet()
            check(el("closePress").waitForExistence(timeout: 4) && el("closePress").isHittable, "U6 the share sheet closes back to the Press")
            if el("closePress").exists { tap("closePress", "Close Press") }
        }
        back()

        // 7. A notebook, and moving the poem into it.
        tap("notebooksMenu", "Notebooks")
        if app.buttons["New notebook\u{2026}"].waitForExistence(timeout: 5) {
            app.buttons["New notebook\u{2026}"].firstMatch.tap()
            if wait("notebookName", "U7 the name field shows") {
                el("notebookName").tap()
                el("notebookName").typeText("Harbor")
                tap("notebookDone", "Done")
            }
        } else { check(false, "U7 New notebook on the shelf") }
        sleep(2)
        step("U11-new-notebook")
        tap("notebooksMenu", "Notebooks")
        tapButton("All poems")
        sleep(1)
        guard card("Low Tide").waitForExistence(timeout: 5) else { check(false, "U7 the poem is in All poems"); return }
        card("Low Tide").press(forDuration: 1.2)
        if app.buttons["Move to"].waitForExistence(timeout: 3) {
            app.buttons["Move to"].tap()
            tapButton("Harbor")
        } else { check(false, "U7 Move to in the hold menu") }
        sleep(1)
        step("U12-moved")

        // 8. Search.
        tap("searchPoems", "Search")
        el("searchPoems").typeText("harbor")
        sleep(1)
        check(card("Low Tide").exists, "U8 search finds the poem by a word in it")
        step("U13-search")
        if app.buttons["Clear the search"].waitForExistence(timeout: 3) {
            app.buttons["Clear the search"].tap()
        } else { check(false, "U8 the search can be cleared") }
        sleep(1)

        // 9. Duplicate, then delete one, then restore it from the Wastebasket.
        guard card("Low Tide").waitForExistence(timeout: 5) else { check(false, "U9 the poem is listed after search"); return }
        card("Low Tide").press(forDuration: 1.2)
        tapButton("Duplicate")
        sleep(1)
        let copy = card("Low Tide")
        copy.swipeLeft()
        tapButton("Delete")
        check(el("toastAction").waitForExistence(timeout: 4), "U9 delete offers Undo")
        step("U14-deleted")
        sleep(7)
        tap("notebooksMenu", "Notebooks")
        if wait("wastebasket", "U9 Wastebasket on the shelf") {
            tap("wastebasket", "Wastebasket")
            sleep(1)
            step("U15-wastebasket")
            let restore = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Restore'")).firstMatch
            check(restore.waitForExistence(timeout: 4), "U9 the deleted poem waits in the Wastebasket")
            if restore.exists { restore.tap() }
            sleep(1)
            tapButton("Close")
        }

        // 10. Settings: change something, see the voice page and export.
        app.buttons["Settings"].firstMatch.tap()
        sleep(1)
        step("U16-settings")
        if el("readingVoice").waitForExistence(timeout: 3) {
            tap("readingVoice", "Reading voice")
            sleep(1)
            step("U17-reading-voice")
            back()
        }
        if el("exportPage").exists {
            tap("exportPage", "Export")
            if el("exportAll").waitForExistence(timeout: 3) {
                tap("exportAll", "Export all")
                sleep(3)
                step("U18-export")
                dismissShareSheet()
            }
            back()
        }
        app.buttons["Done"].firstMatch.tap()

        // 11. A cold relaunch at the end: everything is where it was left.
        open()
        sleep(2)
        if el("poemTitle").exists { back() }
        tap("notebooksMenu", "Notebooks")
        check(app.buttons["Harbor"].waitForExistence(timeout: 5), "U11 the notebook survived a relaunch")
        step("U19-final-shelf")
        tapButton("Harbor")
        sleep(1)
        check(card("Low Tide").exists, "U11 the moved poem is in its notebook after a relaunch")
        step("U20-final-notebook")
    }

    /// default-dark: the core set.
    func testAuditDefaultDark() {
        cfg = "default-dark"
        firstRunAndCoreLoop(["-LNAppearance", "dark"])
        removeAndCreate(["-LNAppearance", "dark"])
        settingsAndHelp(["-LNAppearance", "dark"])
        emptyStates(["-LNAppearance", "dark"])
        freeVersusPaid(["-LNAppearance", "dark"])
    }

    /// alt-look: each Press style and typeface the product ships. The app's own screens have only light and dark.
    func testAuditAltLook() {
        cfg = "alt-look"
        pressStyles(["-LNAppearance", "light"])
    }

    /// big-text: the core set at Accessibility XXXL.
    func testAuditBigText() {
        cfg = "big-text"
        let args = ["-LNAppearance", "light", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        firstRunAndCoreLoop(args)
        removeAndCreate(args)
        settingsAndHelp(args)
        emptyStates(args)
        freeVersusPaid(args)
        heavyData(args)
        readingAndCapture(args)
    }

    /// small-phone: the core set on the smallest iPhone the runner has (the workflow picks the device).
    func testAuditSmallPhone() {
        cfg = "small-phone"
        firstRunAndCoreLoop(["-LNAppearance", "light"])
        removeAndCreate(["-LNAppearance", "light"])
        settingsAndHelp(["-LNAppearance", "light"])
        freeVersusPaid(["-LNAppearance", "light"])
        heavyData(["-LNAppearance", "light"])
    }

    // MARK: Journeys

    /// J1 first run and J2 the core loop: write, stanza, margin, keep, versions, Press, back to the notebook.
    private func firstRunAndCoreLoop(_ look: [String]) {
        let t0 = Date()
        launch(look + ["-LNShowWelcome", "YES"])
        guard wait("startWriting", "welcome appears") else { return }
        time("launch-to-welcome", since: t0)
        step("J1-01-welcome", audit: true)

        let t1 = Date()
        tap("startWriting", "Start writing")
        guard wait("poemTitle", "editor opens") else { return }
        time("start-to-editor", since: t1)
        step("J1-02-editor-new", audit: true)
        check(app.keyboards.firstMatch.waitForExistence(timeout: 3), "J1 new poem opens with the keyboard up (a place to type)")

        let title = el("poemTitle")
        title.tap()
        title.typeText("Low Tide\n")
        let titleValue = (title.value as? String) ?? ""
        check(!titleValue.contains("\n"), "J1 Return in the title goes to the poem, not a new title line (title now: \(titleValue.debugDescription))")

        let body = el("poemBody")
        body.tap()
        body.typeText("The harbor empties like a held breath,\nboats leaning on their own reflections,\ngulls rehearsing the same three notes")
        body.typeText("\n\n")
        body.typeText("I came down to the water to be told\nnothing")
        step("J2-01-editor-typing")

        tap("keyboardMore", "More")
        step("J2-02-keyboard-more-menu")
        app.tap()
        tap("keyboardSetAside", "Set aside")
        step("J2-03-line-in-margin")

        tap("keyboardDone", "Done")
        sleep(1)
        step("J2-04-editor-resting", audit: true)

        tap("editorOptions", "Craft")
        step("J2-05-craft-menu")
        app.tap()

        if el("openVersions").exists {
            tap("openVersions", "Versions")
        } else {
            // At the largest text sizes Versions is the first item in Options.
            tap("editorOptions", "Options")
            app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'version'")).firstMatch.tap()
        }
        sleep(1)
        step("J2-07-versions", audit: true)
        back()

        // J3 (part): Discard in the margin.
        if app.buttons["Discard"].waitForExistence(timeout: 3) && app.buttons["Discard"].firstMatch.isHittable {
            app.buttons["Discard"].firstMatch.tap()
            sleep(1)
            let asked = app.sheets.firstMatch.exists || app.alerts.firstMatch.exists
            check(asked || app.buttons["Undo"].exists, "J3 Discard in the margin asks first or offers Undo")
            step("J3-01-margin-after-discard")
        } else {
            check(false, "J3 margin Discard is reachable")
        }

        let t2 = Date()
        tap("openPress", "Press")
        guard wait("closePress", "Press opens") else { return }
        time("press-open", since: t2)
        step("J2-08-press", audit: true)
        app.swipeUp()
        step("J2-09-press-lower", audit: true)
        tap("closePress", "Close Press")

        back()
        guard wait("newPoem", "notebook shows after leaving the poem") else { return }
        step("J2-10-notebook-one-poem", audit: true)
    }

    /// J3 every removal and J4 creating something new.
    private func removeAndCreate(_ look: [String]) {
        launch(look + ["-LNShowWelcome", "YES"])
        guard wait("seeExample", "welcome appears") else { return }
        tap("seeExample", "See an example poem first")
        guard wait("poemTitle", "example opens") else { return }
        back()
        guard wait("newPoem", "notebook appears") else { return }

        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Low Tide'")).firstMatch
        if card.waitForExistence(timeout: 5) {
            // A swipe can fail to register on a slow runner: try up to three times until Delete shows.
            for _ in 0..<3 where !app.buttons["Delete"].exists {
                card.swipeLeft()
                sleep(1)
            }
            step("J3-02-swipe-actions")
            tapButton("Delete")
            sleep(1)
            step("J3-03-delete-poem-undo")
            check(el("toastAction").exists, "J3 deleting a poem offers Undo")
            if el("toastAction").exists { el("toastAction").tap() }
            sleep(1)
            guard card.waitForExistence(timeout: 3), card.isHittable else { check(false, "J3 the card is back after Cancel"); return }
            card.press(forDuration: 1.2)
            sleep(1)
            step("J3-04-poem-context-menu")
            tapButton("Move to")
            sleep(1)
            step("J4-01-move-to-submenu")
            app.tap()
        } else {
            check(false, "J3 the example poem's card is in the notebook")
        }

        tap("notebooksMenu", "Notebooks")
        step("J4-02-notebooks-menu")
        tapButton("New notebook\u{2026}")
        let field = el("notebookName")
        if field.waitForExistence(timeout: 5) {
            step("J4-03-new-notebook-sheet")
            field.tap()
            field.typeText("Summer poems")
            tap("notebookDone", "Done")
            sleep(1)
            step("J7-01-empty-notebook", audit: true)
        } else {
            check(false, "J4 New notebook asks for a name")
        }

        tap("editNotebook", "Edit")
        tap("deleteNotebook", "Delete this notebook")
        sleep(1)
        step("J3-05-notebook-deleted-undo")
        check(el("toastAction").exists, "J3 deleting a notebook offers Undo")
        sleep(1)
        step("J3-06-after-notebook-deleted")
    }

    /// J6 Settings: every row opens its screen and comes back. J11 learning how it works. J9 Restore is findable.
    private func settingsAndHelp(_ look: [String]) {
        launch(look + ["-LNForceLocked", "YES", "-LNDemoData", "heavy"])
        guard wait("newPoem", "notebook appears") else { return }
        let t = Date()
        tapButton("Settings")
        guard app.buttons["Done"].waitForExistence(timeout: 10) else { check(false, "J6 Settings opens"); return }
        time("settings-open", since: t)
        step("J6-01-settings", audit: true)

        // Five groups. Purchases live on Papers and typefaces (The Press); export on its own page.
        let help = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'how lineation works'")).firstMatch
        check(help.exists, "J11 Settings has a way to learn how Lineation works, inside the app")
        var tries = 0
        while !app.buttons["papersPage"].isHittable && tries < 4 { app.swipeUp(); tries += 1 }
        if app.buttons["papersPage"].exists {
            app.buttons["papersPage"].tap()
            check(app.buttons["Restore purchases"].waitForExistence(timeout: 5), "J9 Restore purchases is findable in Settings")
            if app.buttons["More papers and typefaces"].exists {
                app.buttons["More papers and typefaces"].tap()
                sleep(2)
                step("J6-02-unlock-sheet", audit: true)
                dismissSheet()
            }
            if app.buttons["Restore purchases"].firstMatch.isHittable { app.buttons["Restore purchases"].firstMatch.tap() }
            // Restore raises Apple's sign-in alert on a simulator with no account; cancel it so the walk goes on.
            let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
            for host in [app, springboard] where host.alerts.buttons["Cancel"].waitForExistence(timeout: 5) {
                host.alerts.buttons["Cancel"].tap()
                break
            }
            sleep(3)
            step("J6-03-after-restore")
            app.navigationBars.buttons.element(boundBy: 0).tap()
            sleep(1)
        } else {
            check(false, "J9 Papers and typefaces is in Settings")
        }

        var back = 0
        while !app.buttons["exportPage"].isHittable && back < 4 { app.swipeDown(); back += 1 }
        if app.buttons["exportPage"].waitForExistence(timeout: 3) {
            app.buttons["exportPage"].tap()
            if app.buttons["exportAll"].waitForExistence(timeout: 3) {
                app.buttons["exportAll"].tap()
                sleep(3)
                step("J6-04-export-share-sheet")
                dismissShareSheet()
            } else {
                check(false, "J6 Export is offered when there are poems")
            }
            app.navigationBars.buttons.element(boundBy: 0).tap()
            sleep(1)
        } else {
            check(false, "J6 Export is in Settings")
        }

        app.swipeUp()
        sleep(1)
        step("J6-05-settings-lower", audit: true)
        // Acknowledgements: credits, each opening its licence as a page.
        if el("acknowledgements").waitForExistence(timeout: 3) {
            tap("acknowledgements", "Acknowledgements")
            sleep(1)
            step("J6-06-acknowledgements", audit: true)
            for row in ["Newsreader", "CMU Pronouncing Dictionary"] {
                let b = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", row)).firstMatch
                if b.waitForExistence(timeout: 3) {
                    b.tap()
                    sleep(1)
                    step("J6-07-license-\(row.prefix(10).replacingOccurrences(of: " ", with: "-"))")
                    app.navigationBars.buttons.element(boundBy: 0).tap()
                    sleep(1)
                } else {
                    check(false, "J6 \(row) credit exists")
                }
            }
            app.navigationBars.buttons.element(boundBy: 0).tap()
            sleep(1)
        } else {
            check(false, "J6 Acknowledgements row exists")
        }
        // Privacy policy and Help and support open Safari; walked on the phone (the site isn't live yet).
        check(app.links["Privacy policy"].exists || app.buttons["Privacy policy"].exists, "J6 Privacy policy row exists")
        check(app.links["Help and support"].exists || app.buttons["Help and support"].exists, "J6 Help and support row exists")
        tapButton("Done")
    }

    /// J7 empty states: a fresh notebook, a filter with nothing in it, a search with no match, a poem with no versions.
    private func emptyStates(_ look: [String]) {
        launch(look + ["-LNShowWelcome", "YES"])
        guard wait("startWriting", "welcome appears") else { return }
        tap("startWriting", "Start writing")
        guard wait("openVersions", "editor opens") else { return }
        step("J7-02-new-poem-no-versions")
        back()
        guard wait("newPoem", "empty notebook appears") else { return }
        sleep(1)
        step("J7-03-blank-notebook", audit: true)

        tapButton("Add the example poem")
        guard wait("poemTitle", "example opens") else { return }
        back()
        guard wait("newPoem", "notebook appears") else { return }
        tapButton("Pressed")
        sleep(1)
        step("J7-04-pressed-filter-empty")
        tapButton("All")

        let search = el("searchPoems")
        if !search.exists { app.swipeDown() }
        if search.waitForExistence(timeout: 3) {
            search.tap()
            search.typeText("zzzz")
            sleep(1)
            step("J7-05-search-no-match")
        } else {
            check(false, "J5 search is visible on the notebook")
        }
    }

    /// J9 free versus paid: a locked style opens the purchase sheet, never a dead end.
    private func freeVersusPaid(_ look: [String]) {
        launch(look + ["-LNShowWelcome", "YES", "-LNForceLocked", "YES"])
        guard wait("seeExample", "welcome appears") else { return }
        tap("seeExample", "See an example poem first")
        guard wait("openPress", "example opens") else { return }
        step("J9-01-example-editor", audit: true)
        tap("openPress", "Press")
        guard wait("closePress", "Press opens") else { return }
        step("J9-02-press-free", audit: true)

        let letterpress = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Letterpress'")).firstMatch
        if letterpress.waitForExistence(timeout: 3) {
            letterpress.tap()
            sleep(1)
            step("J9-03-locked-style-chosen")
            let unlockButton = el("pressShare")
            check((unlockButton.label).hasPrefix("Unlock"), "J9 choosing a locked style turns Share into an Unlock button (now \(unlockButton.label.debugDescription))")
            unlockButton.tap()
            sleep(2)
            step("J9-04-unlock-sheet", audit: true)
            check(app.buttons["Restore purchases"].exists, "J9 the unlock sheet offers Restore purchases")
            check(app.buttons["Close"].exists || app.buttons["Not now"].exists, "J9 the unlock sheet has a word to close it")
            dismissSheet()
        } else {
            check(false, "J9 the Letterpress style is in the style strip")
        }
        tap("closePress", "Close Press")
    }

    /// J8 heavy and odd data: hundreds of poems, long words and titles, other scripts, emoji, a long poem.
    private func heavyData(_ look: [String]) {
        let t = Date()
        launch(look + ["-LNDemoData", "heavy"])
        guard wait("newPoem", "heavy notebook appears") else { return }
        time("heavy-launch-to-list", since: t)
        step("J8-01-heavy-list", audit: true)
        for _ in 0..<6 { app.swipeUp(velocity: .fast) }
        step("J8-02-heavy-after-fast-scroll")
        for _ in 0..<8 { app.swipeDown(velocity: .fast) }

        let search = el("searchPoems")
        if search.waitForExistence(timeout: 3) {
            let ts = Date()
            search.tap()
            search.typeText("Отлив")
            time("search-typed", since: ts)
            sleep(1)
            step("J8-03-search-russian")
            // Clear the search text first, then leave the search, so the full list comes back.
            if app.buttons["Clear the search"].exists { app.buttons["Clear the search"].tap() }
            else if search.buttons["Clear text"].exists { search.buttons["Clear text"].tap() }
            if app.buttons["Cancel"].exists { app.buttons["Cancel"].firstMatch.tap() }
            else if app.buttons["Close"].exists { app.buttons["Close"].firstMatch.tap() }
            if app.keyboards.firstMatch.exists { app.keyboards.buttons.element(boundBy: app.keyboards.buttons.count - 1).tap() }
            sleep(1)
        }

        for (title, name) in [("جزر", "arabic"), ("Word", "long-word"), ("The longest title", "long-title"), ("干潮", "japanese")] {
            let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
            // On a small screen the cards at the top push poems below the fold: scroll until it shows.
            var looks = 0
            while !(card.exists && card.isHittable) && looks < 5 { app.swipeUp(); looks += 1 }
            if card.waitForExistence(timeout: 3) {
                card.tap()
                if wait("poemTitle", "\(name) poem opens") {
                    sleep(1)
                    step("J8-04-editor-\(name)", audit: name == "arabic")
                    back()
                    _ = wait("newPoem", "back to the list")
                }
            } else {
                check(false, "J8 the \(name) poem is in the list")
            }
        }

        let longPoem = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'A very long poem'")).firstMatch
        if longPoem.waitForExistence(timeout: 3) {
            longPoem.tap()
            if wait("openPress", "long poem opens") {
                step("J8-05-long-poem-editor")
                tap("openPress", "Press")
                if wait("closePress", "Press opens") {
                    sleep(1)
                    step("J8-06-press-too-long")
                    if app.buttons["Use PDF page"].exists {
                        app.buttons["Use PDF page"].tap()
                        sleep(1)
                        step("J8-07-press-pdf-pages")
                    } else {
                        check(false, "J8 a too-long poem offers Use PDF page")
                    }
                    tap("closePress", "Close Press")
                }
                back()
            }
        }
        tap("notebooksMenu", "Notebooks")
        step("J8-08-notebooks-menu-long-name")
        tapButton("All poems")
    }

    /// Forms, scansion and rhymes: the craft tools, and whether rewriting a poem can be undone.
    private func formsAndCraft(_ look: [String]) {
        launch(look + ["-LNShowWelcome", "YES"])
        guard wait("seeExample", "welcome appears") else { return }
        tap("seeExample", "See an example poem first")
        guard wait("editorOptions", "example opens") else { return }
        tap("editorOptions", "Options")
        tapButton("Form")
        tapButton("Villanelle")
        sleep(1)
        step("C-01-form-bar")
        let guide = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Villanelle'")).firstMatch
        if guide.waitForExistence(timeout: 3) {
            guide.tap()
            sleep(1)
            step("C-02-form-guide", audit: true)
            tapButton("Arrange my lines into the form\u{2019}s stanzas")
            sleep(1)
            step("C-03-after-arrange")
            check(app.buttons["Undo"].exists || el("alreadyInForm").exists
                  || app.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] 'version'")).firstMatch.exists,
                  "C rearranging the poem offers Undo, says the earlier text is in Versions, or says it's already in form")
            tapButton("Done")
        }
        tap("editorOptions", "Options")
        tapButton("Scansion")
        sleep(1)
        step("C-04-scansion", audit: true)
        tapButton("Done")
        tap("editorOptions", "Options")
        tapButton("Correct a syllable count")
        sleep(1)
        step("C-05-correct-syllables", audit: true)
        tapButton("Done")
    }

    /// Quick capture from a shortcut, the reading view, and a notebook's cover.
    private func readingAndCapture(_ look: [String]) {
        launch(look + ["-LNShowWelcome", "YES", "-LNSimulateCapture", "A line arrives on the stairs"])
        guard wait("poemBody", "quick capture opens the editor") else { return }
        check(!el("startWriting").exists, "quick capture skips the welcome")
        check(app.keyboards.firstMatch.waitForExistence(timeout: 5), "quick capture puts the cursor in the poem")
        step("R-01-quick-capture", audit: true)
        tap("keyboardDone", "Done")
        tap("openReading", "Read")
        guard wait("closeReading", "reading view opens") else { return }
        sleep(1)
        step("R-02-reading-whole", audit: true)
        tapButton("Line by line")
        sleep(1)
        step("R-03-reading-line-by-line", audit: true)
        tap("closeReading", "Close reading")
        back()
        guard wait("notebooksMenu", "notebook appears") else { return }
        tap("notebooksMenu", "Notebooks")
        tapButton("New notebook\u{2026}")
        let field = el("notebookName")
        guard field.waitForExistence(timeout: 5) else { check(false, "new notebook sheet"); return }
        field.tap()
        field.typeText("Harbor")
        tap("notebookDone", "Done")
        sleep(1)
        step("R-04-notebook-no-cover")
        tap("editNotebook", "Edit")
        guard wait("notebookBlurb", "edit notebook opens") else { return }
        step("R-05-edit-notebook", audit: true)
        el("notebookBlurb").tap()
        el("notebookBlurb").typeText("Poems written by the water")
        tapButton("Sea cover")
        tap("notebookDone", "Done")
        sleep(1)
        step("R-06-notebook-cover", audit: true)
    }

    /// alt-look: every style in Story, square and PDF, with each typeface.
    private func pressStyles(_ look: [String]) {
        launch(look + ["-LNShowWelcome", "YES"])
        guard wait("seeExample", "welcome appears") else { return }
        tap("seeExample", "See an example poem first")
        guard wait("openPress", "example opens") else { return }
        tap("openPress", "Press")
        guard wait("closePress", "Press opens") else { return }
        for style in ["Letterpress", "Night", "Plain", "Sea", "Blush"] {
            // Sea and Blush sit behind More.
            if app.buttons["morePapers"].exists { app.buttons["morePapers"].tap() }
            let b = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", style)).firstMatch
            if b.waitForExistence(timeout: 3) {
                b.tap()
                app.swipeDown()
                sleep(1)
                step("A-\(style.lowercased())", audit: style == "Night")
            } else {
                check(false, "alt-look \(style) is in the style strip")
            }
        }
        for format in ["Square", "PDF page"] {
            if app.buttons[format].exists {
                app.buttons[format].tap()
                sleep(1)
                step("A-format-\(format.lowercased().replacingOccurrences(of: " ", with: "-"))")
            }
        }
        for face in ["Typewriter", "Sans"] {
            if app.buttons[face].exists {
                app.buttons[face].tap()
                sleep(1)
                step("A-typeface-\(face.lowercased())")
            }
        }
        tap("closePress", "Close Press")
    }

    // MARK: Helpers

    private func launch(_ args: [String]) {
        app.terminate()
        app = XCUIApplication()
        // Reading keeps its controls up during the walk (they hide after 2 s for a reader).
        app.launchArguments = ["-LNInMemory", "YES", "-LNHideTips", "YES", "-LNSkipPressSetup", "YES", "-LNKeepChrome", "YES"] + args
        app.launch()
    }

    private func el(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @discardableResult
    private func wait(_ id: String, _ what: String, timeout: TimeInterval = 10) -> Bool {
        let ok = el(id).waitForExistence(timeout: timeout)
        check(ok, what)
        return ok
    }

    private func tap(_ id: String, _ what: String) {
        let e = el(id)
        // At the largest text sizes some buttons sit below the fold (the welcome page scrolls): scroll as a person would.
        if e.waitForExistence(timeout: 5) && !e.isHittable {
            var tries = 0
            while !e.isHittable && tries < 5 {
                // A short drag, not a fling, so it doesn't overshoot.
                let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
                let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
                from.press(forDuration: 0.05, thenDragTo: to)
                tries += 1
            }
        }
        if e.exists && e.isHittable { e.tap() } else { check(false, "can tap \(what)") }
    }

    private func tapButton(_ label: String) {
        let b = app.buttons[label].firstMatch
        if b.waitForExistence(timeout: 5) { b.tap() } else { check(false, "button \(label.debugDescription) exists") }
    }

    private func back() {
        let b = app.navigationBars.buttons.element(boundBy: 0)
        if b.waitForExistence(timeout: 5) { b.tap() } else { check(false, "a back button exists") }
        sleep(1)
    }

    private func dismissSheet() {
        for label in ["Not now", "Close"] where app.buttons[label].exists {
            app.buttons[label].firstMatch.tap(); sleep(1); return
        }
        let top = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        top.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1.0)))
        sleep(1)
    }

    /// The share sheet's own Close sits on top of the screen's Close; tap the topmost one that can be tapped.
    private func dismissShareSheet() {
        for label in ["Close", "Cancel"] {
            if let b = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", label, label)).allElementsBoundByIndex.last(where: { $0.isHittable }) {
                b.tap(); sleep(1); return
            }
        }
        let top = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12))
        top.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
        sleep(1)
    }

    /// iOS 26 shows a confirmation dialog as a popover with no Cancel button; a tap outside it cancels.
    private func cancelDialog() {
        let cancel = app.buttons["Cancel"].firstMatch
        if cancel.exists && cancel.isHittable {
            cancel.tap()
        } else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.66)).tap()
        }
        sleep(1)
    }

    private func check(_ ok: Bool, _ what: String) {
        print("CHECK|\(cfg)|\(ok ? "pass" : "FAIL")|\(what)")
    }

    private func time(_ step: String, since start: Date) {
        print("TIME|\(cfg)|\(step)|\(String(format: "%.2f", Date().timeIntervalSince(start)))")
    }

    /// A picture, and for main screens the machine rule checks.
    private func step(_ name: String, audit: Bool = false) {
        let shotName = "\(cfg)-\(name)"
        let s = app.screenshot()
        let a = XCTAttachment(screenshot: s)
        a.name = shotName
        a.lifetime = .keepAlways
        add(a)
        if let dir = ProcessInfo.processInfo.environment["SHOTS_DIR"] {
            let url = URL(fileURLWithPath: dir, isDirectory: true)
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try? s.pngRepresentation.write(to: url.appendingPathComponent("\(shotName).png"))
        }
        guard audit else { return }
        accessibilityAudit(name)
        targets(name)
        copy(name)
    }

    private func accessibilityAudit(_ screen: String) {
        do {
            try app.performAccessibilityAudit(for: .all) { issue in
                let who = issue.element.map { "\($0.elementType.rawValue):\($0.label.prefix(60))" } ?? "-"
                print("AUDIT|\(self.cfg)|\(screen)|\(issue.auditType.rawValue)|\(issue.compactDescription)|\(who)")
                return true
            }
        } catch {
            print("AUDIT|\(cfg)|\(screen)|error|\(error.localizedDescription)|-")
        }
    }

    private func targets(_ screen: String) {
        let kinds: [XCUIElement.ElementType] = [.button, .switch, .textField, .link, .segmentedControl, .slider]
        for kind in kinds {
            for e in app.descendants(matching: kind).allElementsBoundByIndex where e.exists && e.isHittable {
                let f = e.frame
                if f.width < 44 || f.height < 44 {
                    print("TARGET|\(cfg)|\(screen)|\(kind.rawValue)|\(e.label.prefix(50))|\(Int(f.width))x\(Int(f.height))")
                }
            }
        }
    }

    private func copy(_ screen: String) {
        let banned = ["please", "click", "simply", "just", "easy", "oops", "awesome"]
        var texts = app.staticTexts.allElementsBoundByIndex.map(\.label)
        texts += app.buttons.allElementsBoundByIndex.map(\.label)
        for t in Set(texts) where !t.isEmpty {
            let lower = t.lowercased()
            let words = Set(lower.components(separatedBy: CharacterSet.letters.inverted))
            let hits = banned.filter { words.contains($0) }
            if t.contains("!") || t.contains("\u{2014}") || !hits.isEmpty {
                print("COPY|\(cfg)|\(screen)|\(t.prefix(80))")
            }
        }
    }
}
