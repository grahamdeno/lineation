# Lineation: fresh-eyes design review, round two (award bar)

Reviewer: a Fable agent that had never seen the app, working from an Apple Design Award juror's point of view.
Date: 2026-12-16. Build reviewed: 1013 (commit ffe1335).

Basis:
- Screenshots of build 1013: all 41 light, 10 dark and 8 xl.
- Every file in `App/Lineation/Features`, plus `Design/Theme.swift`, `Services/AppLock.swift`, `Services/QuickCapture.swift` and `App/LineationApp.swift`.
- The design system README and tokens.json.

What it didn't use:
- It didn't open docs/audit or docs/roadmap.md, so any overlap with the first review is independent confirmation.
- No screenshots exist of the notebook shelf, the unlock sheet, the import sheet, the Versions screen with several versions, or the app's own lock page. Those are judged from source only.

This is a review, not an approved plan. Nothing here is a story until it is read back and approved.

## 1. Verdict

- Today it would not win an Apple Design Award, and it would not get an editorial feature. After one focused release it could be a credible "new apps we love" candidate.
- The idea, the privacy position, the accessibility work and the Press are at the right level.
- The writing page itself is what's in the way:
  - At the default size, ordinary ten-syllable lines wrap (light-04, light-10).
  - Two notes can stack above the poem (light-22).
  - The craft tools live in three menus, and the manual needs 30 entries to explain them (light-33, light-34).
- An award app's main screen looks better than paper and explains itself. This one isn't there yet. Everything else below is polish by comparison.

## 2. What already works (award-grade only)

- **Poems set in plum ink on a white page.** One color means "this is the poem". It is distinctive and survives dark mode (light-41, dark-04).
- **The pressed page.** A restrained broadside: title, hung lines, short rule, date in italic, small credit (light-55, light-56). The welcome leads with it (light-01).
- **Press and hold to ink the page.** Haptics grow firmer as it inks, and there are VoiceOver actions (`PressView.swift` 237-282). This is a real signature moment.
- **Nothing is lost.**
  - Delete goes to a 30-day wastebasket with Undo (light-50, light-51).
  - Versions save on their own, and restore saves the current text first.
  - Margin and text changes share one undo step (`PoemTextView.swift` 59-77).
- **Accessibility depth.**
  - A Lines rotor speaks the line number, syllables and rhyme letter.
  - Every gesture has a named action.
  - Increase Contrast has its own colors.
  - Toasts wait for VoiceOver (`PoemTextView.swift` 553-585, `WastebasketView.swift` 136-141).
- **Honest paywall.** Each paid paper shows the writer's own poem, with a plain statement of what stays free (`PressView.swift` 504-573).
- **Plain, warm copy** in most places: "Set aside, not deleted", "Let it rest", "A blank page."

## 3. Screen-by-screen cleanup

Effort is S, M or L. Impact runs from 1 to 5.

| # | Screen | Change | Why | Effort | Impact |
|---|---|---|---|---|---|
| 1 | Welcome (light-01, dark-01) | Cut the four numbered points to one line under the name: "Your line breaks stay yours. Every draft is kept. Nothing leaves this iPhone unless you share it." Keep the page, the name and "Start writing". | The button clips point 3, and point 4 (privacy, the strongest promise) is below the fold. | S | 4 |
| 2 | Welcome | The sample page shows a fixed date, "December 6, 2025" (`WelcomeView.swift` line 11). Use today's date or drop the date line. | The first screen shows a stale date. | S | 2 |
| 3 | Welcome xl (xl-01) | At accessibility sizes, cap the name at 44 pt and show only the one-line promise. | At xl the first screen is just the name and half a sentence. | S | 3 |
| 4 | Welcome to editor | On "Start writing", straighten the tilted page from -2 degrees to 0, grow it into the blank writing page and bring the keyboard up at once. With Reduce Motion, cross-fade. | The first tap becomes the app's first signature moment. Today the cover dismisses and there is a 450 ms wait (`EditorView.swift` 227). | M | 4 |
| 5 | All poems, top bar (light-08) | Keep "Notebooks" and "Settings" as words. Add a visible search field in the bottom bar beside "New poem". | The design system puts New poem "beside search", but no search field shows in any screenshot. `.searchable` hides it above the list (`NotebookView.swift` 282). | M | 5 |
| 6 | All poems, filters | Remove "Drafts". The chips become "All", "Pressed" and "Margin lines". | "Drafts" means "never shared", so a finished private poem stays a draft forever. Its empty state ("Every poem here has been shared from the Press") shows the idea is odd. | S | 3 |
| 7 | All poems, filters xl (xl-07) | Wrap the chips with `FlowLayout`, as the design system says. | The chips sit in a sideways scroller, so "Pressed" is cut off at xl. | S | 3 |
| 8 | Top card: Today's line (light-28, light-52) | Keep one filled button per screen. The card's actions become text: "Start from this line" (plum, semibold) and "Another line" (secondary). The whole card is tappable. | The black "Start from this line" competes with the black "New poem" 480 pt below it. | S | 4 |
| 9 | Top card: Year in Lines (light-08) | Same treatment: "Open it" as plum text, "Not now" as secondary. | Same problem of two primary buttons. | S | 3 |
| 10 | Top card: line back from a margin | Rename "Put it back in the poem" to "Put back"; "Let it rest" stays. The label "BACK FROM OCTOBER" becomes "From the margin of 'Title', October". | Shorter, and the tracked capitals blow up at xl (xl-07). | S | 2 |
| 11 | Top card and poem cards | Align the edges: top cards are inset 16, poem cards and chips 20 (`NotebookView.swift` 347 vs 253). Use 20 for all. | The 4 pt misalignment is visible in light-28. | S | 3 |
| 12 | Poem card (light-08) | Never cut a line mid-word ("gulls reh…"). Show only the first line, wrapped with a hanging indent to two rows at most. The meta line stays. | Truncating a line of verse contradicts the first design rule. | S | 4 |
| 13 | Poem card, swipe | Add a leading swipe, "Read". The trailing swipes stay "Move" and "Delete". | Reading takes one gesture. The words stay in the hold menu. | S | 3 |
| 14 | Poem card, hold menu | Replace "Move to a notebook" with a submenu listing the notebooks. Add "Copy text". | Removes the separate dialog step and gives a way to export one poem as text. | S | 4 |
| 15 | Month headers | Group by date first written, not date last changed (`NotebookView.swift` 79), or label the headers "Changed December 2026". | Poems jump to another month when edited. | S | 2 |
| 16 | New poem button (light-08, light-50, light-26, xl-07) | Make it one component. Today there are three: a bottom-bar capsule, a rounded rectangle with an icon on the empty page, and a text link in an empty notebook. Use the bottom-bar capsule everywhere and let it scale with text size. | The three don't match, and at xl the pill stays small and covers a card. | S | 4 |
| 17 | Empty All poems (light-50) | Keep "A blank page." Cut the body to "Write your first poem." Keep "Add the example poem". | The body repeats the welcome. | S | 2 |
| 18 | Empty notebook (light-26) | Remove the "New poem" text link; the bar button is right there. | Duplicate action. | S | 2 |
| 19 | Empty search, Pressed and Margin lines | Good as written. Change the "No margin lines yet" copy to "Set a line aside while you write and it waits here." | Removes the menu directions. | S | 1 |
| 20 | Notebooks menu (light-27) | Order it: All poems, the notebooks, a divider, "All notebooks", "New notebook…", a divider, "Wastebasket". Move "Edit" and "Delete this notebook" to a small "Edit" word beside the notebook title. | Actions on the open notebook belong on its page. The wastebasket is about poems, not a setting. | M | 3 |
| 21 | Notebook page header (light-44) | Replace the 6 pt color band with a small book (36 by 48, with a spine, radius 2) to the left of the description. | The shelf draws real books, but the page reduces the cover to a line that reads as a progress bar. | S | 3 |
| 22 | Notebook shelf (source only) | Put The Year in Lines on the shelf as a book. Make "New notebook…" a dashed empty book in the grid instead of a full-width black button. | The year book is a book, not a setting. | M | 3 |
| 23 | New and Edit notebook (light-43) | Focus the name field when a new notebook opens. Show the "n of 140" counter only past 100. Put the section labels "Name", "Description" and "Cover" in one label style. | Saves a tap and cuts noise. | S | 2 |
| 24 | Move dialog | Remove it once #14 lands. Delete the unused rename alert: `startNaming` is never called (`NotebookView.swift` 126-134, 684). | Dead UI path. | S | 1 |
| 25 | Editor, measure (light-04, light-10) | Make a ten-syllable line fit on one row at the default size on a 393 pt screen: left gutter 44 to 30, right gutter 48 to 38, default poem size 20 to 19. Add "Fit my longest line" to the size picker. | The editor wraps "The harbor empties like a held breath," while Reading fits it (light-41). This is the biggest single flaw. | M | 5 |
| 26 | Editor xl (xl-02, xl-03) | At accessibility sizes, hide both gutters by default and never break inside a word ("reflectio / ns"). Show "Line 2 · about 9 syllables" in the status line for the cursor's line. | At xl the poem gets about 200 pt of width. | M | 4 |
| 27 | Editor, empty (light-02, light-30) | Show one prompt, not three. Keep "First line" on the page. Shrink the title placeholder to a quiet "Add a title" row. Remove "Start with a line. Return starts the next one." | The code itself says most poems are titled last, yet the 28 pt "Title" is the loudest thing on a new page. | S | 4 |
| 28 | Editor, status line (light-03) | Remove "Saved" and keep the counts. Show "Earlier version saved" once, as a toast with "See", not in the status line. | "Saved" flashes for three seconds on every keystroke, but silent saving is the promise. | S | 3 |
| 29 | Editor, notes (light-22, light-23b) | Enforce the one-note rule: while a form bar is showing, tips wait (`EditorView.swift` 243-249 shows both). | The poem starts 290 pt down. | S | 4 |
| 30 | Gutter tip (light-10) | Replace it with a first-run label drawn in the gutter itself: "line" above the numbers and "syllables, estimated" above the counts, fading after the first edit. | Teaches in place and removes a card. | M | 2 |
| 31 | Keyboard bar (light-03) | Make the bar "Set aside", "Rhymes", "More" and "Done". Move "Stanza break" into More, and rename More's items "Move up", "Move down", "Join with next line", "Breath mark", "Stanza break" and "Undo". | Pressing Return twice already makes a stanza. Setting a line aside is the app's own idea and deserves the first slot. | S | 5 |
| 32 | Bottom bar, resting (light-04) | Use three equal-width capsules: "Versions", "Craft" and "View". Craft holds Form, Rhyme letters, Sound patterns, Scansion and Correct a syllable count. View holds numbers, counts, size and typeface. | "Poem" is a grab bag today (form, notebook, keep, scansion, help), and the bar is left-heavy with empty space. | M | 4 |
| 33 | Editor, notebook and help | The notebook moves to the status line as a tappable name ("Harbor · 6 lines"). "Keep this version" moves to Versions. "How Lineation works" leaves the editor. | Each item goes where the writer would look for it. | M | 3 |
| 34 | Margin panel (light-53) | Animate the line travelling from the poem into the panel. When the panel is closed, show a "Margin · 2" capsule on the keyboard bar. | The bar that opens the Margin is hidden while typing (`EditorView.swift` 154). | M | 4 |
| 35 | Today's line in the Margin (light-53, light-54) | Don't put another poet's line in the Margin. Show it as a quiet italic epigraph above the first line, with "Hide". Keep it out of Margin lines. | The Margin means "my lines, set aside". Today "Put back" would insert "Under the wide and starry sky, (Robert Louis Stevenson)" into the writer's poem. | M | 4 |
| 36 | Margin lines list (light-54) | Rename "Use" to "New poem". Keep "Put back". | "Use" doesn't say what happens. | S | 2 |
| 37 | Form bar (light-22) | Show "Sonnet · 6 of 14" and "Guide". Drop the truncated middle ("aim for 10 syllables ·…"). | A permanent bar shouldn't hold truncated text. | S | 3 |
| 38 | Form guide (light-23) | Title the notes "Where it differs", not "To look at". Label the right column once ("rhyme", "syllables asked"). Use a curly apostrophe in "doesn't" (`Craft.swift` 308). Wrap lines with the hanging indent. | An unlabeled "A 10" reads as the line's own count, and the straight apostrophe breaks the app's own rule. | S | 3 |
| 39 | Words sheet (light-24) | Tapping a word should not silently replace the looked-up word (`EditorView.swift` 317-322); offer "Replace 'breath'" and "Copy". When the cursor's word has no stress, look up the line's last word instead. Use chips, not a segmented control. | Writers look up a rhyme for one line to use on another. The dead end in light-24 is the first thing a new user sees after tapping Rhymes at the start of a line. | M | 4 |
| 40 | Scansion (light-21, dark-21) | Set each mark above its syllable instead of in a separate row. Show rhyme letters only when two lines share one. | "A B C D E F" on an unrhymed poem is noise, and marks that don't line up with the words are hard to read. | M | 3 |
| 41 | Syllable correction sheet | Fine as it is. Rename the title "Syllable counts" to "Correct counts". | Matches the menu word. | S | 1 |
| 42 | Versions (light-07) | Restore without the confirmation dialog, with a toast "Restored version 3" and "Undo". Move "Keep this version" into the card header as a word toggle. Wrap lines with the hanging indent. | Restore is already safe, so the dialog is a wasted step. The wrapped line in light-07 has no indent. | S | 4 |
| 43 | Versions, play | Keep "Play the drafts". Add a light tick per version, and let a tap on the card pause it. | A small finish on a strong feature. | S | 2 |
| 44 | Reading, whole (light-41) | Center a short poem a little above the middle, as the pressed page does. Replace the segmented control with one word button, "Line by line". | The poem sits in the top third and the lower half is blank. | S | 3 |
| 45 | Reading, line by line (light-42) | Remove "Show the whole poem"; it wraps to two rows and duplicates the mode switch. Keep "Back" and "Next line". Fade each new line in; today the text swaps with no animation (`ReadingView.swift` 158-160). | Three buttons for one gesture. | S | 3 |
| 46 | Press, top (light-05, light-55) | Remove the handle and the instruction paragraph. Show one caption under the page, "Hold the page to press it", until the first press. Widen the page from 250 to 300. | Today there are three ways to do one thing, plus a paragraph to explain them. The handle reads as a scroll bar, and at xl the paragraph fills the screen (xl-04, xl-05). | M | 5 |
| 47 | Press, papers (light-05, light-06) | Swipe the page itself to change paper, with the paper's name and dots under it. Keep the swatch row as the word alternative, fully visible above the bottom bar. | The swatches are cut off on first view. Choosing on the page is one gesture with a live result. | M | 4 |
| 48 | Press, details (light-06) | Use one field, "Name on the page"; empty means no name. Remove the separate "My name" switch. Keep "Date first written" and the credit switch. | Two controls for one decision. | S | 3 |
| 49 | Press, format | Add a fourth format, "Text", that shares the poem as plain text. | Today an image or PDF is the only way to export a single poem. | S | 3 |
| 50 | Press, landing | After the ink completes, let the page rest for 400 ms before the share sheet rises. | The share sheet covers the payoff. | S | 3 |
| 51 | Press, full size (light-56) | Add "Share". Do the same on pages opened from the Pressed row. | A pressed page in the gallery is a dead end today (`PressView.swift` 576-607). | S | 3 |
| 52 | Press, too long | The copy is clear; shorten it to "Too long for one image. Use PDF page, or select lines first." | Three sentences is too many for a warning. | S | 1 |
| 53 | Unlock (source) | Retitle it "More papers and typefaces". Keep the pager and the free list. | The title names papers only. | S | 1 |
| 54 | Settings (light-09, dark-09) | Make four groups: "Your poems" (Export, Bring poems in), "The page" (Today's line, Between stanzas, Name on the page), "Privacy" (Lock, the no-network statement, policy) and "About" (How it works, papers, licenses, version). Remove Year in Lines and Wastebasket from here. | Two sections are both titled "Privacy", and the three rows at the top aren't settings. | M | 4 |
| 55 | Settings, footers | One sentence each. For the page: "The stanza mark shows when reading and on pressed pages." | The current footers run to three sentences and fill the screen at xl (xl-09). | S | 2 |
| 56 | Settings, "Paper follows the time of day" | Remove the switch. Either drop the effect or keep it without a setting. | The four grays differ by only a few values (#F8F8F7 to #EBEBEE). A change nobody can see shouldn't cost a row and a paragraph. | S | 2 |
| 57 | How Lineation works (light-33, light-34) | Add search. Move the public-domain legal sentence to Acknowledgements. Aim to delete half the entries as items 31 to 35 make the tools visible. | A long manual is a sign of hidden features. | M | 3 |
| 58 | Wastebasket (light-51) | Hold a row to preview the poem. After a restore, show a toast "Restored 'Low Tide'" with "Open". | Nothing confirms a restore today. | S | 2 |
| 59 | Year in Lines (light-57) | Make the two buttons the same height and radius. Remove "Counts, never comparisons." Let a tap on the cover page through the book. | The chip (44 high, radius 8) sits beside the primary button (48, radius 10), and the footer defends against something that isn't on screen. | S | 2 |
| 60 | Lock page (source; light-59 shows only the system passcode sheet) | Add the app's hanging-line mark above the name. Keep "Your poems are locked." and "Unlock with Face ID". | Gives the cover an identity in the app switcher. | S | 2 |
| 61 | Toast (light-50) | Good. Use radius 10 on the action to match the buttons, and add a light haptic on Undo. | Consistency. | S | 1 |
| 62 | Import sheet (source) | Good. When several lines are pasted into an empty poem, offer "Make the first line the title". | Brings the import logic to where people actually paste. | M | 3 |
| 63 | Alerts | "Couldn't make the file", export failed, empty wastebasket and clear corrections are all clear. Fix the straight apostrophe in "Notebooks' poems" (`WastebasketView.swift` 64). | Typography rule. | S | 1 |
| 64 | Dark mode (dark-28, dark-05) | Works. Section 4 covers the button color differing between modes. | Brand consistency. | S | 3 |

## 4. Components, typography and the design system

**Fix the source of truth first.** tokens.json and the README disagree, and some values are missing from one side:
- Poem title: 24/title2 in one, 28/title in the other. The code uses `.title`.
- Body and button text: 16 in one, 17 in the other.
- The radius note says "three values" but lists four.
- `accentPressed` and `warning` are in tokens but not in `Theme.swift`.
- Rhyme colors, notebook covers and the year-book cover (#3A1846) are in code but not in tokens.

**Merge**
- One poem-lines component with the hanging indent, used everywhere a poem line shows. Today the version cards (light-07), the form guide (light-23), the hold preview, scansion and the Margin lack the indent.
- One "New poem" button; three exist today.
- One note component for the gutter tip, margin tip, press hint and form bar. `EditorView.swift` has four hand-built copies.
- One top-card button style; `NotebookView.swift` has three copies (365-377, 418-428, 504-513).
- One chooser. Reading, Words and the Press selection use segmented controls, though the design system says chips replace them.

**Standardize**
- Radius:
  - `control` and `button` both 10; chips at 8 next to buttons at 10 look like a mistake in light-05 and light-57.
  - `card` 12.
  - `page` 2. A sheet of paper has near-square corners, and at 6 the page looks like a card.
- Page margin: add `spacing.page: 20`. The code uses 16, 20, 24 and 28.
- Section labels: use one style, sentence case, footnote, semibold, secondary. Today there are tracked capitals ("TODAY'S LINE", "FORMAT"), sentence-case semibold ("Privacy") and month headers. Tracked capitals stay only on the pressed page.
- Serif weights: tokens list 400 and 500, but the code also uses 600 in eight places. Either add 600 for pressed titles and bar titles only, or drop those to 500.
- Serif scale tokens:
  - display 44
  - largeTitle 34
  - title 28
  - heading 20/500
  - line 20 (proposed 19)/1.35
  - preview 16
  - note 16 italic
- Motion: add `motion.standard: spring(response 0.35, damping 0.86)` and `motion.quick: 0.2 easeOut`. The code uses fixed curves at 0.2, 0.25, 0.3, 0.35 and 0.45, with no springs.

**Rename**
- "More" stays.
- The "Poem" menu becomes "Craft".
- "Use" becomes "New poem".
- "Drafts" is removed.
- "Show all notebooks" becomes "All notebooks".

**Change a stated rule (Graham's call)**
- Filled buttons are near-black by day and plum at night, so the light and dark screenshots look like two products (light-28 vs dark-28).
- The reviewer would use a plum fill in both modes: #4F2463 in light, white text, about 11:1. It would also hold to one filled button per screen.

## 5. Interaction and design mechanics

**Signature moments to finish**
1. **Press.** Hold the page, the ink rises, a haptic lands, the page rests, then share. It is already the best thing here. Remove the competing handle.
2. **Set aside.** The line should visibly travel to the Margin, and travel back on "Put back". Today it disappears and a panel slides in (`EditorView.swift` 648-660).
3. **Play the drafts.** Keep it, and add ticks.
4. **Open a poem.** The card zoom exists (`NotebookView.swift` 105). Match the card's first-line position to the editor's first line so the text doesn't jump.
5. **First launch.** The tilted page becomes the writing page (item 4).

**Gestures**
- Dragging a line by its number shows only a 2 pt plum rule (`PoemTextView.swift` 627-630). Instead, lift the line, let the neighboring lines part, and drop it with a light tap.
- The swipe left on a line number is undiscoverable, and the number column is under 44 pt wide. Keep it as a shortcut once "Set aside" is on the keyboard bar.
- The syllable counts are tappable, but the column is only about 40 by 27 pt. Widen the hit area to the row height times 44.

**Haptics**
- Present: set aside, put back, keep, drag, version scrub, press, copy.
- Missing: restore a version, undo from a toast, change paper. Use the same light tap for all three.

**Motion**
- Move to springs.
- Line-by-line reading has no animation at all today.
- With Reduce Motion on, use cross-fades, as the design system already states.

## 6. User journeys

| Journey | Current path | Taps / decisions | Proposed path | What has to change |
|---|---|---|---|---|
| First launch to first line | Open, read the welcome (scroll to see point 4), "Start writing", wait about half a second, type | 1 tap, 1 decision | Same tap; the welcome fits one screen; the keyboard rises with the transition | Items 1, 4 |
| Capture a line quickly | Icon, Face ID if the lock is on, list, "New poem", type. Or the Siri or Action button shortcut | 2 taps from the icon; 1 by shortcut | Hold the icon, "New poem"; or a Control Center or Lock Screen control; or a small widget. Reopen the poem you left if you left it under five minutes ago | Add a Home Screen quick action, a control and a widget (none exist in the project). Resume the last poem |
| Write and revise | Type; Return starts each line. Move a line: More, then "Move line up" per step, or hold and drag the number. Swap a word: cursor, Rhymes, tap (replaces at once) | 2 taps per move; 2 taps per word | Drag a lifted line; Rhymes offers "Replace" or "Copy" | Section 5 gestures; item 39 |
| Set a line aside and bring it back | Cursor on the line, More, "Set line aside in the Margin". Back: "Put back" if the panel is open; if it closed while typing: Done, "Margin", "Put back" | 2 to set aside; 1 to 3 to return | "Set aside" and a "Margin · n" capsule on the keyboard bar; "Put back" | Items 31, 34 |
| Open an older version and restore | "Versions", drag the slider, "Restore this version", confirm "Restore" | 4 taps, 2 decisions | "Versions", drag, "Restore", with an Undo toast | Item 42 |
| Press and share | "Press", "Share", pick a destination. The first time, also decide on the name | 2 taps to the share sheet | The same 2 taps, or one hold on the page. Re-share from the Pressed row in 3 | Items 46, 48, 51 |
| Organize into a notebook | Swipe or hold the card, "Move", pick in a dialog. In the editor: Poem, Notebook, pick | 3 taps | Hold the card, "Move to", pick. Or start the poem inside the notebook: 0 | Item 14 |
| Find a poem | Pull the list down to reveal search (nothing shows it exists), tap, type | 1 hidden gesture + 1 tap | Tap the search field in the bottom bar, type. Search also matches margin lines | Item 5 |
| Read a poem | Hold the card, "Read". Or open it, "Read" | 2 | Swipe right on the card | Item 13 |
| Get poems in | Paste: Settings, scroll, "Paste", "Add". Files: Settings, scroll, "Add poems from text files", pick, Open, "Add" | 3 to 5 taps plus scrolling | "New poem", paste, accept "Make the first line the title". Files: Notebooks menu, "Add from files" | Item 62; move import out of Settings |
| Get poems out | All: Settings, scroll, "Export all poems as text", destination. One poem as text: no direct path | 2 taps plus scrolling; none for one poem | Hold the card, "Copy text" (1 tap after the hold). Or Press, "Text", "Share" | Items 14, 49 |
| Lock | Settings, "Lock with Face ID", Face ID. Unlock is automatic on open | 2 taps | Already one decision. Keep | None |

## 7. Ideas borrowed from the apps researched

| Source | Mechanic | Where it goes in Lineation |
|---|---|---|
| [Things 3, Magic Plus](https://culturedcode.com/things/support/articles/2803582/) | The add button can be dragged into a list so the new item lands where it is dropped | Drag "New poem" onto a notebook on the shelf to start there. Drag a margin line from the panel to an exact place in the poem, instead of "after the cursor" |
| [Drafts](https://apps.apple.com/app/drafts/id1435957248) | The app opens on an empty page with the keyboard already up; capture also works from a widget and Siri | A quick action, a control and a widget for "New poem"; return to the open poem when you come back |
| [iA Writer settings](https://ia.net/writer/support/basics/settings/settings-iphone) and [2025 Apple Design Awards](https://developer.apple.com/design/awards/2025/) | Focus Mode narrows attention to a sentence, a paragraph or a typewriter line, and a line-length setting controls the measure. Apple named iA Writer an Interaction finalist for distraction-free writing | A "Current stanza" focus that dims the other stanzas while typing; the "Fit my longest line" measure setting (item 25); toolbars that hide while scrolling |
| [Bear 2](https://blog.bear.app/2023/07/bear-2-is-here/) | The note list has three preview sizes | A View choice on All poems: titles only, first line, first two lines |
| [Ulysses 21 review, MacStories](https://www.macstories.net/reviews/ulysses-21-brings-revision-mode-to-iphone-and-ipad-alongside-updated-design/) | A dedicated revision mode separates checking from writing, and scattered buttons were gathered into pull-down menus | A "Craft" mode that turns on rhyme letters, sound patterns and scansion marks together, then steps back to a clean page (item 32) |
| [Day One version history](https://dayoneapp.com/guides/troubleshooting/entry-version-history/) | Open the history, tap a revision, tap Restore. It depends on sync and an account | Confirms the simple shape (item 42). Lineation's on-device history with line-level "Put back" is stronger, and the App Store text should say so |
| [Apple Journal announcement](https://www.apple.com/newsroom/2023/12/apple-launches-journal-app-a-new-app-for-reflecting-on-everyday-moments/) | Optional prompts sit beside the writing rather than in it, and the lock is an optional second check | Today's line as an epigraph, never mixed with the writer's own lines (item 35) |
| [Lyricistant](https://apps.apple.com/us/app/lyricistant/id1561506174) | Rhymes follow the word being typed or selected, and the word in use is marked | Underline the word whose rhymes are showing; let the Words sheet follow the cursor while it stays open at half height |
| [Poet's Composer](https://apps.apple.com/app/id6762590283) | A recent poetry notebook with collections and image export, but no craft tools listed | Positioning: line numbers, estimates, versions and typeset pages set Lineation apart, so the store page should lead with them |
| [Or Later: Two-Page Notebook, Indie App Catalog](https://indieappcatalog.com/app/7741) | Pressing Return three times starts another note in the same session; pulling down shows the last seven days | Return three times at the end of a poem offers "Start a new poem here"; pull down on All poems for "This week" |
| [Timefall, Indie App Catalog](https://indieappcatalog.com/app/680ebffd-1530-4ff2-b780-970865d2c530) (TestFlight beta) | Writing is hidden until a later date, then revealed | "Let it rest": hide a draft from the list for a week and bring it back as a top card. No notification, so no nagging |
| [Rank Things, Indie App Catalog](https://indieappcatalog.com/) | Items are compared two at a time | In Versions, "Compare two" shows two versions of a stanza side by side so the writer can choose |
| [Denim and Vocabulary, 2025 Apple Design Awards](https://developer.apple.com/design/awards/2025/) | Apple's notes on both finalists call out custom haptics, smooth transitions and balanced typography | The bar for sections 4 and 5: every transition and tap in the Press and the Margin should feel designed |
| [Speechify, 2025 Apple Design Awards](https://developer.apple.com/design/awards/2025/) | The Inclusivity winner pairs listening with Dynamic Type and VoiceOver support | A "Listen" button in Reading that uses the on-device voice and pauses at line and stanza breaks, for everyone, not only VoiceOver users |

## 8. The award plan: top 10 in order

1. Fix the measure so a ten-syllable line fits at the default size, and fix the xl editor (items 25, 26).
2. Rebuild the editor chrome: one prompt on an empty page, one note at a time, no "Saved", and three clear bar buttons (items 27 to 29, 32, 33).
3. Put "Set aside" on the keyboard bar, and animate the line to and from the Margin (items 31, 34).
4. Make the Press one gesture: remove the handle and paragraph, enlarge the page, swipe for papers, and pause before the share sheet (items 46, 47, 50).
5. Build one poem-lines component with the hanging indent everywhere a line appears (section 4).
6. Add visible search, one "New poem" button and one filled button per screen, and align the cards (items 5, 8, 9, 11, 16).
7. Stop the Words sheet from replacing words silently, and move Today's line out of the Margin (items 35, 39).
8. Reconcile the tokens with the code, then apply the radius, label, margin and motion changes (section 4).
9. Shorten the journeys: restore with Undo, a Move to submenu, Copy text, swipe to read, a quick action and a widget (section 6).
10. Regroup Settings, move Year in Lines and Wastebasket out of it, and trim the welcome to one screen (items 1, 54 to 57).

## 9. Constraints to challenge

- **"Actions are words", applied to every control.**
  - The reviewer agrees for anything unusual, and the back chevron is already an icon.
  - It would allow the system share and search symbols, with VoiceOver labels. That frees width on the keyboard bar for "Set aside".
- **Near-black buttons by day, plum by night.** Covered in section 4. It is a design rule, not a fixed product rule, and it is worth a deliberate decision.
- **Lock before capture.**
  - With the lock on, a quick capture waits for Face ID.
  - Option: allow one new blank poem to be written before unlocking, with nothing else visible.
  - This trades a little strictness for the moment a line arrives. Only worth doing if the privacy position allows it.

Everything else in the fixed list should be said more loudly, not relaxed: no network, no reflow, no guilt mechanics, free writing and export, and syllable counts labeled as estimates.

## Note on sources

Web pages were read through a summarizing fetch. The Lyricistant, Poet's Composer, Bear and Apple pages were stored copies dated October to December 2026.
