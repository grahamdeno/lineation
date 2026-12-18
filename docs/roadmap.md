# Lineation roadmap

The running plan for Lineation. It follows Graham's playbook (grahamdeno/playbook, version 1.5.0): the process,
roles, rules and item format live there and aren't repeated here. This file holds what's specific to Lineation:
where things stand, decisions, the backlog and what shipped.

**To pick up the work:** read "Where things stand", then "Decision log", then "Release scope", in that order.

## Project and chats

- **Claude project:** "App | Poem" (working name before Lineation was chosen).
- **Standing chats:** Poem Product (Opus), Poem Build (Sonnet), Poem Review (Fable), Poem Grok.

## Where things stand (2026-12-17)

- **1.0 submitted to App Review on 2026-12-17** with build 1024 (commit 227c0d8) and the Papers and Typefaces unlock
  (`com.grahamdeno.lineation.unlock`, $5.99, Family Sharing). Manual release: Graham presses Release after approval.
  Available in 174 countries and regions (China mainland left out for 1.0: Apple's security assessment and AIGC
  declaration). Age rating 4+. App Privacy: Data Not Collected.
- Website live at lineation.tangomike.app (support, privacy, four voiced clips).
- Next: the audit walk fixes (journey U13 hold, small-phone Settings swipe, big-text run), roadmap 6k story 3
  (Lineation on the tangomike.app home page, with the App Store link once live), then 1.1 planning.
- App Store Connect: app "Lineation", Apple ID 6841266394, bundle ID `com.grahamdeno.lineation`, SKU `lineation-ios`.
- CI walks the first-run journey and the core flow in light and dark on every run (`CoreFlowUITests`), with
  screenshots printed to the log and crash reports on failure.
- Built under Graham's playbook exception. Before release, still to do: Fable review, UX audit, first-use audit,
  final icon, Graham's approval of the unlock's Product ID and price (Grok
  then creates it), listing, screenshots and App Privacy answers.

## Product specifics

- **Standing rules:** see CLAUDE.md, "Rules that must never be missed".
- **Core flow (regression list):**
  1. Create a poem with a title and two stanzas.
  2. Line numbers and estimated syllable counts update as lines are typed.
  3. A long line wraps with a hanging indent and keeps its line number.
  4. Revise a line; a new version is saved; restore the earlier version.
  5. Cut a line; it appears in the margin; drag it back.
  6. Press the poem in each style and format; the card keeps every line break and stanza break.
  7. Share through the share sheet.
  8. Export the notebook as text; every poem and stanza break is present.
  9. Quit and reopen; everything is still there.
- **Edge cases always checked in Shape:** very long lines; deep indents; many stanzas; a poem too long for one Story
  card; an empty poem; an untitled poem; the largest Dynamic Type size; the smallest supported iPhone; light and dark;
  VoiceOver reading line numbers and syllable counts; free versus unlocked; hundreds of poems with many versions each.
- **Uploads and deploys:** see CLAUDE.md, "Uploads and deploys in this repo".
- **Guard:** `scripts/privacy_guard.py` (arrives with the first code item) enforces no network, accounts, analytics or
  third-party SDKs.
- **Device checks:** to be written in `docs/audit/ux-audit.md` when the app exists.
- **Websites:** lineation.tangomike.app (site/, GitHub Pages, deployed by pages.yml on a ship go; live 2026-12-17).
- **Compiled-in dates or values:** none yet.

## Steps that can't be undone (this product)

- The unlock's Product ID, once Grok creates it.
- The storage model for poems and versions once a build reaches testers: any later change needs a migration that
  Opus reviews and Graham approves.

## Decision log

Newest first. Refined decisions only, never Graham's own words. The full history is in docs/plan.md.

| Date | Decision | Why |
|---|---|---|
| 2026-12-16 | Gaps from both mockup canvases and the review's journeys and borrowed ideas, epic 6i, build 1016; the widget extension and its bundle ID com.grahamdeno.lineation.widgets approved for a Home Screen "Today's line" widget and a "New poem" control | Graham pointed out approved items were missing and approved the widgets |
| 2026-12-16 | The rest of the second review (canvas "Lineation: the rest of the review", pages 11 to 20) approved for 1.0 as epic 6h, build 1015, including the three rule changes: plum filled buttons in both modes, system share and search symbols beside words, and writing one new line from the lock page | Graham's go to build all the latest mockup enhancements and take them to TestFlight |
| 2026-12-16 | Second fresh-eyes review (docs/audit/fable-design-review-2.md): its top 10 approved for 1.0 as epic 6g, build 1014, Opus deciding each open call (listed in 6g). The rest of the review is mocked up next, item by item | Graham's go to implement everything and take it to TestFlight |
| 2026-12-14 | Face ID lock (6f) added to 1.0 for build 1013, with the gutter gestures switched on (the design that passed the diagnosis) | Graham approved the story as read back |
| 2026-12-12 | Build 1011 without the card-to-poem zoom (I9) and with gutter gestures off by default; both to a later round | Both kept taps in the poem from focusing it in UI tests; Graham agreed to drop the zoom 2026-12-12 13:29 |
| 2026-12-12 | App icon: Hanging line (option A), with dark and tinted versions, in build 1010 | Graham picked A of three Plum ink options |
| 2026-12-12 | Fresh-eyes design review (docs/audit/fable-design-review.md) approved in full for 1.0, in two test builds: 1010 (defects, home, editor, Press output, wording, accessibility basics) and 1011 (direct line handling, the press moment and gallery, per-line drafts, icon, welcome, import). Full-resolution images become free; the unlock sells papers and typefaces only. Plum becomes a free house paper. Bundled typefaces: Libre Caslon Text and Courier Prime (Open Font License) | Graham's go to fix everything and take it to TestFlight |
| 2026-12-08 | Bundled lines follow one public-domain rule: original and translation public domain in the US, and author and translator dead more than 70 years; replaces "published before 1929". Lines stay on the device; sources are gathered and checked at build time, never fetched by the app | The app ships worldwide and has a paid unlock; a fixed year goes stale and covers only the US; no network calls |
| 2026-12-08 | Epic 6d (Your thinkers) approved for 1.1 | Graham wants thought-provoking authors in the morning line and to choose his own |
| 2026-12-07 | Palette: Plum ink (graphite neutrals, near-black buttons, plum accent, poems in plum, squarer shapes); no browns anywhere; Epic 6c built for the next test build | Graham chose board H after comparing nine palettes |
| 2026-12-07 | 1.0 scope widened to include Epic 6b's quick capture (App Shortcuts), reading view and notebook covers; the Lock Screen and Home Screen widget waits for a separate go on its new bundle ID and App Group | Graham asked for the next most valuable work in this test build; a widget needs a permanent new bundle ID |
| 2026-12-07 | UX audit fixes approved as proposed (four groups plus polish), with wording as written in docs/audit/findings.md; UX-18 moves to 1.1; merge and one test build approved for them | Graham's go to build everything through TestFlight |
| 2026-11-30 | Playbook exception: build and put the app on Graham's phone without stopping for the usual gates; reviews and audits happen before release | Graham's call, to get the app into his hands |
| 2026-11-30 | Repo created: public grahamdeno/lineation | No server, no data about real people; free Actions minutes |
| 2026-11-30 | Name: Lineation | Clean on the App Store; craft term for line breaks |
| 2026-11-30 | Release roadmap below approved; three additions to 1.0 | Strengthen the core loop without new infrastructure |
| 2026-11-30 | Pricing lean: free core, one-time $5.99 unlock (Letterpress, Night, higher resolution), Family Sharing on | Never charge for writing or getting work back |
| 2026-11-30 | Text export in 1.0; credit line on free output, free to turn off | Keep 1.0 small; discovery without a paywalled mark |
| 2026-11-21 | Go, with a small and frozen 1.0 | Fable's Stage 0 review |
| 2026-11-21 | Concept: Notebook and Press; mockup approved | The affordable, open gap |

## Release scope

- **1.0:** frozen 2026-12-03 as built (Epics 1 to 6) plus the pre-release fixes in docs/audit/findings.md, plus the
  UX audit fixes approved 2026-12-07 (UX-1 to UX-25 except UX-18 and UX-21).
- **Purchases approved:** the unlock (2026-12-03): $5.99 one-time, Family Sharing, `com.grahamdeno.lineation.unlock`. Grok creates it. Lean: one non-consumable unlock at $5.99, Family Sharing on (confirmed at Stage 3).
  The app code uses the proposed Product ID `com.grahamdeno.lineation.unlock`; it is not created until Graham approves it.
- **Go-aheads:** merge and test build under the 2026-11-30 exception.

## Dated checks

- **Before 2027-04-01:** build with the iOS 27 SDK (Xcode 27) on the CI runner; Apple warned on build 1009 that
  uploads made with the iOS 26 SDK stop being accepted then. Sonnet, in Poem Build.

## Backlog

Epics approved 2026-11-30. Stories are shaped (criteria, edge cases, mockups) in Stage 2 before they're Ready.

### 1. Epic: Notebook and editor (1.0)
**Goal:** a calm place to write a poem where the line breaks belong to the writer.

**Context:** approved mockup screens 1 and 2. Syllable counting accuracy is the open technical question.

- Notebook with All, Drafts and Pressed filters; most recently changed first.
- Editor with line numbers, visible stanza breaks and hanging indents on wrapped lines.
- Per-line syllable counts labeled as estimates; per-word correction if cheap.
- Cut lines move to a side margin (ghost lines) and can be dragged back.

**Out of scope:** rhyme, meter and form help (Epic 6).

**Steps:**
1. Syllable-count accuracy test (Sonnet).
2. Shape stories with criteria and edge cases (Opus).

### 2. Epic: Versions (1.0)
**Goal:** revise without fear of losing a draft.

- Versions save automatically; the writer can also keep a version on purpose.
- A timeline the writer can scrub from first draft to current.
- Restore any earlier version or a single earlier line; compare two versions.

**Out of scope:** sync between devices.

### 3. Epic: Press (1.0)
**Goal:** a typeset page that clearly beats a screenshot.

**Context:** the main difference from other apps. Risk: long poems in the Story frame.

- Letterpress, Night and Plain styles in Story, Square and PDF page formats.
- Toggles for the writer's name, the first-written date and the credit line.
- Press a selected line or stanza as its own card.
- Share through the share sheet only.

**Out of scope:** custom fonts and themes (Epic 6); print ordering (held).

**Steps:**
1. Press stress test with hard poems on the design canvas (Opus).

### 4. Epic: Export and unlock (1.0)
**Goal:** writers can always get their poems back, and the app pays for itself fairly.

- Export the whole notebook as plain text.
- One-time unlock for Letterpress, Night and higher-resolution output; restore purchases; Family Sharing.

**Out of scope:** subscriptions, trials.

### 5a. Epic: Notebooks (1.0, added 2026-12-03)
**Goal:** keep separate notebooks of poems.

- Create, rename, delete and switch notebooks; All poems shows everything.
- Move a poem between notebooks from the Notebook or the editor; new poems go into the current notebook.
- Deleting a notebook keeps its poems in All poems. Export is grouped by notebook.

### 5. Epic: Privacy guard (1.0, with the first code item)
**Goal:** the promise that poems stay on the phone is enforced, not just stated.

- `scripts/privacy_guard.py` fails CI on network APIs, analytics, crash reporters or third-party SDKs, with a
  self-test that proves it catches each.

### 6. Epic: Craft tools (1.1, built with 1.0 on 2026-12-03)
**Goal:** show the structure and sound of a poem as it's written.

- Rhyme scheme letters, with rhyming lines sharing a color.
- Sound mode for repeated vowel sounds and first consonants.
- Stressed and unstressed marks, and where a line breaks the meter.
- Form templates (sonnet, haiku, villanelle, ghazal, pantoum, sestina) with villanelle refrains filled in.
- Re-breaking a line by drag or pinch.
- A word strip on long-press with near-synonyms, rhymes and sound-alikes.
- Breath marks carried into Press output.
- Custom fonts and themes in the Press, as part of the unlock.

### 6b. Epic: Quick capture and reading (next after 1.0, approved 2026-12-03)
**Goal:** catch a line the moment it arrives, and read a poem the way it's meant to be read.

**Status (2026-12-07):** stories 1 to 3 built for 1.0 on `feature/capture-reading`; story 4 waits for a go.

1. **Quick capture.** As a writer, I want to start a poem from Siri, Spotlight, the Shortcuts app or the Action
   button so that I can catch a line before it's gone.
   - Given Lineation is closed, when I run Start a poem, then a new poem opens in the notebook I last used with the
     cursor in the poem (`testQuickCaptureOpensNewPoem`).
   - Given the shortcut passes a first line, then the poem starts with that line as text only, trimmed and capped at
     2,000 characters (`testCapturedLineIsTidiedAndKeptAsText`).
   - Given I've never opened the app, then the welcome is skipped (`testQuickCaptureOpensNewPoem`).
2. **Reading view.** As a writer, I want to read a poem full screen, whole or one line at a time, so that I can
   hear it the way a reader will.
   - Given a poem with lines, when I tap Read, then the poem shows with its title and first-written date, my line
     breaks kept and long lines wrapped with a hanging indent (`testReadingKeepsTheWritersLineBreaks`, `testReadingView`).
   - Given Line by line, then Next line shows one more line, skipping stanza breaks, and Show all shows the rest;
     every step is a word button and VoiceOver hears each new line (`testReadingView`).
3. **Notebook covers.** As a writer, I want a short description and a cover color for each notebook so that my
   notebooks feel like separate books.
   - Given a notebook, when I choose Edit this notebook, then I can set its name, a description up to 140
     characters and one of six cover colors or none (`testNotebookCover`).
   - The cover color shows as a band with the name and description; color is never the only signal.
   - Existing notebooks open unchanged: the two new fields have defaults (lightweight migration).
4. **Widget (waiting).** A Lock Screen and Home Screen widget and a Control Center control that start a poem.
   Needs a new bundle ID (`com.grahamdeno.lineation.widget`, permanent) and an App Group to share the notebook.

### 6c. Epic: Reasons to return (approved 2026-12-07)
**Status (2026-12-07):** all eight built on `feature/reasons-to-return`. Stanza marks print on Story, square and PDF.
**Goal:** give writers calm reasons to come back, make every workflow feel finished, and never punish a missed day.
Mockups: [design canvas](https://claude.ai/artifact/RXJ51AwePjv29ZazghvtC4). Drawn from the 2026 Apple Design
Award and App Store Award winners and indie apps (grug, (Not Boring) Camera, Tide Guide, Gravity, Note-Self).

1. **Morning line (create).** A card at the top of All poems shows one public-domain line each morning with
   Begin a poem from it and Another line. No streaks, counts or reminders; skipping changes nothing. Lines come
   from a bundled shelf of public-domain poems (data only). A Home Screen version waits on the widget decision.
2. **Kept lines (lists).** A Kept lines filter gathers margin lines and quick captures from every poem, newest
   first. Once a week one older line returns to the top of that list, never as a notification, with Put it back
   in the poem and Let it rest.
3. **Draft replay (edit).** The Versions slider has a notch per version with a haptic tick, kept versions marked,
   and Play the drafts, which steps through versions one a second; Reduce Motion steps without movement.
4. **Wastebasket (delete).** Deleting a poem or notebook moves it to a Wastebasket for 30 days with every
   version, with Undo at once and Restore later. Adds a deleted date to stored poems and notebooks (a migration:
   Opus reviews, Graham approves before a build reaches anyone else).
5. **Pull to press (share and learn).** The Press inks the poem line by line as a handle is pulled down, with a
   click per line and a firm haptic when the page lands; Share now does the same with one tap. The first press
   sets up paper, ink and typeface in place of a tour.
6. **Paper through the day.** The page's paper shifts in four steps (dawn, day, dusk, night), in cool neutrals and ink blue with no browns (Graham, 2026-12-07). Off in Options;
   Dark Mode always wins; every paper keeps AA contrast.
7. **Stanza ornaments.** Space, dots, star, rule or fleuron between stanzas, drawn, in the reading view and on
   pressed pages. The poem's text keeps its blank line, so export and versions don't change.
8. **Your year in poems.** In December, a private anthology: cover, counts (never comparisons), contents in the
   order written, Choose poems and Save as PDF. Free, like export.

### 6d. Epic: Your thinkers (1.1, approved 2026-12-08)
**Goal:** let the morning line bring the voices the writer finds thought-provoking, including authors they add.
**Context:** the morning line (6c.1) draws from bundled poems only. Lines stay bundled; the app makes no network
calls. Sources are gathered from Project Gutenberg texts and attribution is checked against Wikiquote at build time.

1. **Choose your authors.** As a writer, I want to choose which authors the morning line draws from, so that it
   brings me the voices I find thought-provoking.
   - Given Settings, when I open The page, then "Morning line from" lists every bundled author with a group
     (Poets, Thinkers, Sacred texts) and group shortcuts; at least one author stays on.
   - Given only some authors are on, when the morning line or Another line picks a line, then it comes only from
     those authors.
   - Given a line, then it shows author and work, and the translator where there is one; a line Lineation
     translated reads "translated for Lineation".
   - Given any bundled line, then a unit test confirms it meets the public-domain requirement below.
2. **Add your own lines.** As a writer, I want to add a passage I'm reading with its author, so that my own
   authors join the morning line alongside the bundled ones.
   - Given I add a line with an author, then that author appears in "Morning line from", turned on.
   - Given my own lines, then they stay on the phone and are never bundled or shared.
3. **Requirement: public-domain lines.** A bundled line ships only if the original and any translation are public
   domain in the US and the author and translator died more than 70 years ago. Each line records its source,
   translator and death years; a unit test enforces the rule, and a CI check confirms each line appears word for
   word in its source text.

- **First library:** Nietzsche (Common, Zimmern), Dostoevsky (Garnett), early Jung (1916 English editions), Rumi
  (Nicholson, Whinfield), Tao Te Ching (Legge, Carus, Goddard), Bhagavad Gita (Arnold, Telang, Besant), Kafka
  (translated for Lineation from his lifetime German; Graham approves each line), plus Kierkegaard, Pascal, Marcus
  Aurelius, Montaigne, Emerson, Thoreau, William James where translations qualify.
- **Out of scope:** fetching lines from any network source; downloadable line packs.
- **Open question:** the 1.0 poem lines by Frost, Eliot, Williams, Hughes and Sandburg fail the new rule outside
  the US, and the Dickinson lines use the dashes of a later edition; replace them before 1.0 ships (Graham decides).
- **Steps:** Opus gathers and checks lines; Sonnet builds settings, the data model and the CI source check; Opus
  reviews; Graham approves Kafka lines.

### 6e. Epic: Award review fixes (1.0, approved 2026-12-12)
**Goal:** close the gap between a careful notebook and an award-quality one, per the fresh-eyes review.
**Build 1010:** undo kept through every edit (I1); dark filled buttons at 3:1 (V6); public-domain lines (rule of
2026-12-08); tokens regenerated with a contrast test (C1); New poem in the bottom bar, one top card, empty states,
toast above the bar (V3, V4, C4, C9); the poem on white paper, one note at a time, 20 pt poem type, every-fifth-line
numbers, "≈" estimates and dashes for other scripts, poem text size and a sans option, cursor on the first line,
fewer first-minute tips, a one-time Margin note, put back where the writer is, move line up and down, haptics,
keyboard shortcuts, View and Poem menus (V2, V5, T4 to T9, T11, J2 to J5, J8, I5, I7, I10, C3, C7, C10, A7, A9);
pressed-page typography, centered broadside layout, hanging quotes, Letter or A4, Caslon and Courier Prime, Plum
paper, centered preview with full-size zoom, paper swatches, chips instead of segmented controls, no setup sheet,
Copy beside Share, full resolution for all, the unlock shown on the writer's poem (T1 to T3, V7 to V9, C8, C11, J9);
the new icon (V1); reading view with Previous line, a fading bar and VoiceOver reading with line breaks (I11, C13, A5); wording X1 to
X28; curly apostrophes (T8); radii 8, 10, 12 (V11); red for delete (V12); quiet year stats (V14).
**Build 1011:** drag lines by number and swipe to the Margin (I4), the press moment on the page with a gallery of
pressed pages (I2, I3), per-line Play the drafts (I6), live gutter (I8), zoom transition (I9),
welcome with a pressed poem (V10, J1), import (J6), per-poem export with versions (J10), the Notebooks sheet and
new-notebook sheet (V13, C5), one editor bar style (C6), removed lines in place in Versions (C12), motion set and
Increase Contrast (V15, A3), VoiceOver margin rows (A6).
**Build 1011 as built (2026-12-12):** the gutter gestures (drag a line by its number, swipe a number to the Margin,
tap a number or a count; I4, I8) are built but off by default: with them on, a tap in the poem after editing the
title did not focus it in UI tests. They wait for a device investigation; Move line up/down, keyboard shortcuts and
VoiceOver actions cover the same moves; hold the page to press, with a gallery of pressed pages in the
Pressed filter, kept on the phone (I2, I3); Play the drafts line by line with removed lines shown in place (I6, C12);
welcome led by a pressed poem, buttons that scroll at the largest sizes (V10, J1, A4c);
import from text files or a paste with a first-written date (J6); export each poem with its versions and "Last
exported" (J10); new notebook as one sheet (C5); Increase Contrast colors (A3). Waiting for a later round: zoom from card to poem
(I9; back in round 3, it was not the cause), the Notebooks sheet (V13), one editor bar style (C6), a fuller motion set (V15), VoiceOver margin rows (A6).
**Round 3 (build 1012, 2026-12-12):** the card-to-poem zoom back (I9); a Notebooks shelf with each cover as a small
book (V13); one capsule style for the editor bars (C6); the Margin slides in, filters animate, all under Reduce Motion
(V15); VoiceOver margin lines as one stop with two actions (A6); a diagnostic UI test for the gutter gestures, which
stay off. Its result (run 49022595819): with no gutter gestures (the control) and with the no-extra-views design
(recognizers on the text view with a delegate that admits only gutter touches), a tap in the poem after a title edit
focuses it; with the clear strip views, with or without recognizers, it does not. Next build: switch on the
no-extra-views design after a check on a phone.
**Not done:** Save to Photos as its own button: it needs a new photo-library permission; the share sheet already has
Save Image. The widget waits on its bundle ID decision.

### 6f. Story: Lock with Face ID (1.0, approved 2026-12-14)
As a writer, I want Lineation to lock behind Face ID, so that nobody who picks up my phone can read my poems.
- Off until turned on in Settings, Privacy, "Lock with Face ID"; turning it on asks once to confirm.
- Locks when the app opens and when the writer comes back after being away longer than the chosen time
  (Immediately, 1 minute, 5 minutes; 1 minute by default).
- The iPhone passcode works as a fallback; Touch ID on phones that have it.
- While locked, and in the app switcher, a plain page with the name and an Unlock button shows; no poems.
- Quick capture opens under the lock, so a locked notebook stays locked.
- Nothing leaves the phone; no account; no network.
- **Requirement:** iOS asks permission only when the lock is turned on, with "Lineation uses Face ID to keep your
  poems private." (NSFaceIDUsageDescription).
- **Steps:** Opus builds (2026-12-14), Fable reviews in full (permissions and app start), Graham checks on his phone.

### 6g. Epic: Award review, round two: the top 10 (1.0, approved 2026-12-16)
Goal: the writing page explains itself and looks better than paper; common journeys take fewer taps.
Source: docs/audit/fable-design-review-2.md, section 8; mockups in the Design canvas "Lineation: top 10 design changes".
- **Line width (items 25, 26):** gutters 30 and 38 points; default poem size 19 points; View, Size gains "Fit my
  longest line". At accessibility sizes the gutters are off by default and the status line gives the cursor's line
  and its estimated syllables.
- **Writing page (27 to 29, 32, 33):** "Add a title" in place of a big Title; no instruction line; "Saved" removed
  (a one-time toast says an earlier version was saved, with See); one note at a time; the form bar reads "Sonnet ·
  6 of 14"; bottom bar Versions, Craft, View (plus Margin); the notebook is a tappable name in the status line;
  Keep this version lives in Versions; help leaves the editor.
- **Set aside (31, 34):** keyboard bar Set aside, Rhymes, More, Done; Stanza break and Undo move into More; a
  "Margin · n" item when the Margin is closed; the line lifts and drifts toward the Margin.
- **Press (46, 47, 50, 52):** no handle and no instruction paragraph; "Hold the page to press it" until the first
  press; a larger page; swipe the page to change paper, with its name and dots; swatches right under the page; a
  0.4-second rest before Share; a one-line too-long warning.
- **Hanging indent everywhere (section 4):** one poem-lines component in Versions, cards, the hold preview and the
  Margin; cards show the first line only, two rows at most.
- **All poems (5, 6, 8, 9, 11, 16):** a visible search field beside New poem (it also finds margin lines); Drafts
  removed; top-card actions are words; cards line up at 20 points; one New poem component.
- **Rhymes and Today's line (35, 39):** tapping a word offers Replace and Copy; chips replace the segmented control;
  a word with no stress looks up the line's last word; Today's line becomes an epigraph above the new poem with Hide,
  never in the Margin or a pressed page.
- **Design system (section 4):** tokens reconciled with the code (title 28, body 17, poem 19, weights, covers);
  radius 10 for controls and buttons, 2 for the page; spacing.page 20; sentence-case section labels; motion tokens.
- **Fewer taps (section 6):** Restore without a confirmation, with Undo; Keep in the version card's header; Move to
  as a submenu; Copy text; swipe right to Read; Share on a pressed page in the gallery; a Home Screen quick action
  "New poem".
- **Settings and welcome (1, 2, 54 to 56):** Settings in groups (Your poems, The page, Privacy, Papers and typefaces,
  Syllable counts, About); The Year in Lines and Wastebasket move to the Notebooks menu; "Paper follows the time of
  day" and its effect removed; one-sentence footers; the welcome's four points become one line; the sample page
  shows today's date; the name holds at 44 points at accessibility sizes.
**Open calls, decided by Opus:** 19 points plus Fit my longest line (both); "Poem" renamed "Craft"; "Saved" dropped;
Stanza break moved into More; the handle removed (VoiceOver keeps a named Press action); cards show the first line
only; Drafts removed; the epigraph never appears on pressed pages; filled buttons stay near-black by day (the Plum
ink palette Graham chose 2026-12-07; the reviewer's plum-in-both suggestion is left for Graham); the widget and Lock
Screen control stay deferred (bundle ID decision), so 1.0 gets the Home Screen quick action only; the time-of-day
paper is removed.
**Not in this build:** the welcome-to-editor page transition (item 4), the line returning visibly on Put back,
whole-card taps on top cards, reopening the last poem within five minutes, and the remaining review items, which are
mocked up next.
**Steps:** Opus builds (2026-12-16), Fable reviews the diff, test build 1014, Graham checks on his phone.

### 6h. Epic: Award review, round two: everything else (1.0, approved 2026-12-16)
Source: docs/audit/fable-design-review-2.md outside its top 10; mockups in the canvas "Lineation: the rest of the review".
- **Reading:** a short poem sits a little above the middle; one word switches mode; line by line shows one line large
  with the next faint, Back and Next line only, fading between lines; **Listen** reads the poem with the on-device
  voice, pausing at line and stanza breaks.
- **Notebooks:** the open notebook shows a small book and its description, with Edit beside it (Delete lives in the
  edit sheet); poems group by when they were first written, with This week first; the shelf has The Year in Lines as
  a book, a dashed New notebook book, and New poem here on each notebook; the description counter shows past 100; the
  unused rename alert is gone. All poems can show titles only, the first line, or the first two lines.
- **Gutter and form guide:** the gutter tip card becomes "line" and "syllables, estimated" labels in place, gone
  after the first edit; the form guide labels its right column once and wraps lines with the hanging indent.
- **Scansion:** marks sit over each word's syllables; rhyme letters show only where two lines share one.
- **Versions:** a light tick at each version while playing, tap to pause; Compare with now puts one earlier stanza
  back (saved first, with Undo), keeping the rest of the poem exactly.
- **Press:** one "Name on the page" field (empty means none); a Text format that shares plain text (never locked);
  the unlock is titled "More papers and typefaces"; Share carries its symbol.
- **Help and Wastebasket:** How it works is searchable and ten entries shorter; the public-domain note moves to
  Acknowledgements; Wastebasket rows preview on hold, and Restore says so with Open.
- **Year in Lines and lock:** two matched buttons, no footer, the cover pages through the book; the lock page shows
  the app's mark and offers Write a new line: a blank page only, kept as a new poem, nothing shown before unlocking.
- **Writing mechanics:** a dragged line lifts with a shadow; Current stanza focus (View) dims the other stanzas while
  typing; a pasted poem with a short first line offers it as the title; Start writing straightens the welcome page
  into the editor; syllable counts have a wider tap area.
- **Let it rest:** a poem leaves the list for a week and returns as a top card (Open it, Another week). No
  notification.
- **Rules changed:** filled buttons are plum in both modes (CLAUDE.md and the design system updated).
**Steps:** Opus builds (2026-12-16), Fable reviews the diff, test build 1015, Graham checks on his phone.

### 6i. Epic: Award review, round two: the gaps (1.0, approved 2026-12-16)
Items approved in the two canvases or in the review's journeys and borrowed ideas that builds 1014 and 1015 missed.
- Rhymes underlines its word in the poem, and at half height follows the cursor (the poem stays usable).
- Put back shows the line arriving in its place.
- Top cards are whole targets for their main action.
- Reopening within five minutes of leaving mid-poem returns to that poem.
- At the largest sizes the poem is set small enough that no word breaks across rows.
- Dragging a line by its number: the lines part where it will land.
- The Move dialog is gone (Move to is in the hold menu); the shelf has a New poem to drag onto a notebook.
- How it works has 16 entries.
- **Widget (new target LineationWidgets, bundle ID com.grahamdeno.lineation.widgets):** a Home Screen and Lock Screen
  "Today's line" widget (tap starts a poem with it as the epigraph) and a "New poem" control for the Lock Screen,
  Control Center and the Action button. Only bundled lines; no poems are shared with the extension; no App Group.
- Drag a margin line from the Margin into an exact place in the poem; the editor's bottom bar steps aside while
  scrolling down; Craft has "All craft marks"; Return three times at the end offers a new poem; "Add poems from
  files" in the Notebooks menu adds to the open notebook.
- The privacy guard now also scans App/Shared and App/LineationWidgets.
**Not in this build:** matching the card-to-poem animation exactly (needs a phone); App Store text (Stage 6).
**Steps:** Opus builds (2026-12-16), Fable reviews in full (new target, signing, privacy guard), test build 1016.

### 6j. Story: A better voice for Listen (approved 2026-12-16; 1.0, test build 1020)
As a writer who hears my poem read aloud, I want Lineation to show me how to get a natural voice and to use it as
soon as I have it, so that my poem sounds like a person reading it.
- Given only basic English voices on the phone, when Listen finishes for the first time, then one card offers
  "Show me how" and "Not now"; Not now means it never shows again.
- Given Show me how, then a page lists the path in the Settings app in the words this iOS uses ("Spoken Content" on
  iOS 18, "Read & Speak" on iOS 26). No Open Settings button: Apple only lets an app open its own page there,
  which would land the writer in the wrong place (Opus's call, 2026-12-16, on Graham's "your best suggestions").
- Given a Premium or Enhanced English voice appears while Lineation is open or on return, then "[Voice] is ready."
  shows with Listen again, and Listen uses that voice without a setting.
- The directions stay in Settings as "Get a better voice", beside Reading voice. Nothing leaves the phone.
**Mockup:** canvas "Lineation: the rest of the review", artboard 21. Graham picks the details before it's Ready.
**Steps:** Opus mockup (done 2026-12-16); Graham's choices; Sonnet builds; Fable reviews.

### 6k. Epic: Show Lineation working on its website (Stage 6, approved 2026-12-17)
**Goal:** a visitor understands what Lineation does in under a minute, without installing it.
**Out of scope:** app changes, accounts, analytics, outside players or embeds.
- **Story 1, short videos on lineation.tangomike.app.** As a visitor, I want to watch short clips of the app in use,
  so that I see how it works before I download it. Four clips, 15 to 30 seconds: write and every draft is kept;
  read or listen; press a page; it stays on your phone.
  - Given the page, then each clip is an MP4 served from the site itself, muted and looping, with captions, a
    poster image and a written description; with Reduce Motion on, clips don't autoplay; the page reads fully
    without them.
  - Every frame of the app comes from real recordings of the app. Only the sample poem "Low Tide" appears. No
    stock people, cloned voices, or music without a licence Graham approves. Narration, if any, uses Grok's voices,
    never an Apple system voice, and never a voice imitating a real person; Graham approves each script. Voice only,
    no music (Graham, 2026-12-17).
- **Story 2, screenshots.** As a visitor, I want to see the main screens, so that I know what the app looks like.
  Four to six screenshots, each with a one-line caption.
- **Story 3, Lineation on the tangomike.app home page.** As a visitor to tangomike.app, I want a short
  introduction to each app, so that I can find the one I want. An image, two sentences and a link per app, in the
  home page's style.
**Steps:** Opus records raw footage and screenshots (build.yml with film on); Grok edits the four videos from that
footage; Opus writes captions and page text, Graham approves; Sonnet builds the pages; Fable reviews; live on
Graham's ship go.

### 7. Epic: Practice and play (1.2)
**Goal:** reasons to start a poem and to come back.

- Constraint dice; cut-up word tiles; erasure from bundled public-domain texts; found poetry from the writer's own
  drafts; a commonplace book with epigraphs; form suggestions from a fixed list (not AI); a year-end chapbook.

### 8. Epic: Voice and reading (1.3)
**Goal:** let a poem be heard and read at the poet's pace.

- Read-aloud check marking pauses and stumbles; a recorded reading pinned to the words; a line-by-line reading mode.
- Needs microphone and speech recognition permissions.

### 9. Epic: Circles (2.0)
**Goal:** share drafts with a few chosen people, not the public.

- Workshop circles of 4 to 6 with structured feedback; anonymous first read; margin notes; marking the line that
  stayed; replying in form; collaborative poems; sealed letters, optionally unlocked by date or place; shared lines
  linking back to the full poem.
- Needs a server or iCloud sharing, a security review and moderation.

## Held for a separate decision

- A shared daily one-word prompt with a feed, and a slow feed. Reverses the 2026-11-21 decision against an open
  community.
- Ordering a printed broadside or postcard. Needs a print partner, payments and shipping.

## Small follow-ups

- 1.1: UX-18, a screen that explains when the notebook can't be opened, instead of closing.

- None yet.

## Shipped

- **1.0**, build 1024, commit 227c0d8: submitted to App Review 2026-12-17 (ship go: "ship 1.0 at 227c0d8").
  Live date recorded when Graham releases it.
