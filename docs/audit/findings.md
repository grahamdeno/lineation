# Lineation audit findings

Every finding from reviews and audits, with its severity (4 blocks, 3 must fix, 2 fix or log, 1 optional) and status.

## Fable pre-release review, 2026-12-03 (main at b1a7ee9): not yet

| # | Severity | Finding | Fix | Status |
|---|---|---|---|---|
| 1 | 4 | The unlock opened everything in Apple's sandbox, which App Review and TestFlight use | Unlock automatically only in Debug builds; test-build notes appear only in Debug | Fixed on `fix/pre-release` |
| 2 | 4 | No privacy manifest | `PrivacyInfo.xcprivacy`: no tracking, no collected data, UserDefaults reason CA92.1 | Fixed on `fix/pre-release` |
| 3 | 4 | No privacy policy or support page | `site/` home, privacy and support pages for lineation.tangomike.app; Settings links; named guard exception with self-test | Fixed on `fix/pre-release`; page text waits for Graham's approval; deploy waits for Grok's Pages and DNS setup and a ship go |
| 4 | 3 | The Press truncated silently and allowed Share when a poem didn't fit | PDFs run onto extra pages (PR #7); image formats turn off Share and offer Use PDF page; message corrected | Fixed (#7 merged; rest on `fix/pre-release`) |
| 5 | 3 | Suggestions could include slurs from the pronouncing dictionary | Encoded blocklist filters rhymes, near rhymes and sound-alikes; counts unchanged; unit test | Fixed on `fix/pre-release` |
| 6 | 3 | Large text: gutter clipping, bottom bar, unlock sheet, typeface labels | Gutter sized to text, bottom bar wraps, unlock sheet scrolls, shorter labels, a CI walk at the largest accessibility size | Fixed on `fix/pre-release` |
| 7 | 2 | The example poem could carry the writer's name; "Words" label unclear | Example marked "Example", cards show no name or date; keyboard label is now "Rhymes" | Fixed on `fix/pre-release` (Graham approved) |
| 8 | Process | Always-review list not reviewed; no UX audit or first-use audit | Separate Opus review of storage, Press renderer, purchase code and guard; UX audit; Fable first-use audit | Open |

## Decisions recorded with this review (2026-12-03)

- 1.0 scope frozen as built plus these fixes. Anything failing an audit at severity 3 or 4 that can't be fixed in one
  round moves to 1.1: the word strip first, then the form guides.
- Unlock confirmed: $5.99, one-time, Family Sharing on, Product ID `com.grahamdeno.lineation.unlock`, covering
  Letterpress, Night, Sea and Blush, the Typewriter and Sans typefaces, and 1080 by 1920 images.

## UX audit run 1: code review and first-use review, 2026-12-07 (main at eea5ed7)

Configs: all five (see [ux-audit.md](ux-audit.md)); the walk's pictures and machine checks are added to this section
when the run is reviewed. Severity: 4 blocks or loses data, 3 people will stumble, 2 slows or confuses, 1 cosmetic.

| # | Sev | Where | What a person sees | Fix | Status |
|---|---|---|---|---|---|
| UX-1 | 3 | Editor, new poem (J1) | Start writing opens a page with the keyboard down and an empty body with no prompt. Nothing says where the poem goes | Open a new poem with the cursor in the title and the keyboard up; show "First line" in the empty body; Return in the title moves to the first line | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-2 | 3 | Whole app (J11) | No way to learn the tools inside the app. Rhymes, Move line to margin, Join with next line, Breath mark, forms, scansion and correcting counts are found only by accident; the welcome can't be seen again | A "How Lineation works" screen in Settings, offline: each tool, what it does and where it lives, plus Show the welcome again | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-3 | 2 | Form guide (C) | Arrange my lines and Fill in the repeated lines reshape the poem in one tap. Words aren't lost, but the writer's stanza breaks are, and the text before may not be in Versions | Save a version first, then show "Your earlier layout is in Versions" with Undo | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-4 | 2 | Editor, new poem (J1, J2) | "0 versions" and no "Saved" for five minutes; reads as not saved | Status shows "Saved on this iPhone" once there's text; the chip reads "Versions" until the first one | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-5 | 3 | Editor gutter, Options (J1) | Two columns of numbers with no key; syllable counts aren't labeled as estimates (a product rule) | Status line explains once: "Numbers on the right are estimated syllables"; toggle reads "Syllable counts (estimates)" | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-6 | 2 | Editor status (J2) | "Version kept" shows for 2 seconds and VoiceOver never hears it | Announce it; keep it on screen 3 seconds | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-7 | 2 | Notebook filters (J7) | Drafts or Pressed with nothing in them says "Nothing here yet." | "No pressed poems yet. Poems you share from the Press show here." and the Drafts equivalent | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-8 | 2 | Press, Notebook (J2, J5) | A poem is marked Pressed when the file is made, even if the share sheet is cancelled | Mark it only when the share completes | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-9 | 2 | Settings (J6, J12) | Export failing says nothing; Clear my syllable corrections clears with no question | An alert when export fails; ask before clearing | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-10 | 2 | Navigation bars, Welcome (big-text) | Navigation titles are fixed at 34 and 17 points and the welcome title at 44, so they don't grow with text size | Scale them with the person's text size | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-11 | 2 | Unlock sheet (J9) | No word to close it; before the purchase exists it shows "Unlock" with no price, then an error | Add "Not now"; show the price, or say the unlock isn't available yet before the tap | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-12 | 2 | Press, long poem (J8) | The first Press of a long poem opens on Story with Share turned off | When the poem doesn't fit the last format used, open on PDF page and say why | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-13 | 1 | Editor, empty poem | Press is greyed with no reason | Hint reads "Write a line to press it" for VoiceOver; keep the button | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-14 | 1 | Empty notebook | Add the example poem adds another copy each time | Open the existing example if there is one | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-15 | 1 | New notebook alert (J4) | A blank name does nothing, silently; two notebooks can share a name | Turn off Create until there's a name; add a number to a repeated name | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-16 | 1 | Settings | No app version shown, which support needs | Version and build at the bottom of Settings | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-17 | 2 | Margin panel (J3) | Discard removes the line at once, with no question or Undo (it can still be found in earlier versions) | Undo for a few seconds, or ask | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-18 | 2 | Launch (J12) | If the notebook can't be opened the app closes with no message | A screen that says so and how to get help; for 1.1 | Open, proposed for 1.1 |
| UX-19 | 1 | Versions (J2) | Put back gives no sign it worked; added lines are shown by shading alone | "Put back" becomes "Back in the poem"; add a small "+" mark to added lines | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-20 | 1 | Margin panel | Opens with the default animation, which may slide | Fade only | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-21 | 3 | Settings links (J6, J11) | Privacy policy and Help and support open pages that aren't live yet | Deploy the site (needs Graham's approval of the page text, Grok's Pages and DNS setup, and a ship go) | Open, waiting on the site |

**Holds:** the welcome; every poem and notebook delete asks first; restoring a version saves the current text first;
a locked look opens the purchase sheet, never a dead end; Plain works free in every format; no guilt mechanics; no
copy-rule words anywhere; privacy statements match what the code does.

## UX audit run 1, walk results: run 47843171399 (audit/ux-1.0), 2026-12-07

Pro iPhone light, dark and Press looks; Pro iPhone at Accessibility XXXL; iPhone 16e. 69 pictures. Every config
stopped at the delete dialog (test-side, below), so J4 to J9 were walked from code this run and are walked in run 2.

The walk confirmed UX-1 (no keyboard; Return in the title adds a second title line), UX-10 (navigation titles and the
welcome don't grow) and UX-17 (Discard with no Undo), and found:

| # | Sev | Where | What a person sees | Fix | Status |
|---|---|---|---|---|---|
| UX-22 | 3 | Editor at Accessibility XXXL (big-text J2-04) | The press hint and the margin rows break words mid-word and clip: "Hap- py w...", "Pres s", "Dis-" | Stack the text above its buttons at accessibility sizes; the margin header wraps | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-23 | 2 | Welcome, press hint, margin, Versions (all configs) | Word buttons ("See an example poem first", "Put back", "Discard", "Not now") are 18 points tall to tap | A text button style with a 44 by 44 point tap area | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-24 | 2 | Notebook toolbar (all configs) | The Notebooks button shows only a books icon on iOS 26 (36 by 36), breaking "actions are words" | The word "Notebooks" | Fixed on `fix/ux-audit`; confirm in walk run 2 |
| UX-25 | 2 | Every poem-font text (Apple's audit, all configs) | Poem titles, cards and the welcome don't follow a text-size change made while the app is open | Poem fonts built relative to a text style | Fixed on `fix/ux-audit`; confirm in walk run 2 |

**Test-side:** iOS 26 shows confirmation dialogs as popovers with no Cancel button, so "Cancel" wasn't found and the
next gesture stopped the walk. The walk now taps outside the popover and checks the screen before each gesture.

**Known false alarms (checked by eye on the pictures):** contrast on the toolbar's Press, Close and Settings (iOS 26
glass behind accent text; the words read clearly); contrast on "New poem" (white on #B3261E is 6.5:1; the shadow
confuses the check) and the "Sea" style label; "Text clipped" on the editor status line at default size (the picture
shows the whole line). Segmented controls (31 points) and switches (28 points) are Apple's standard controls, and
their rows are 48 points; listed by the target check, kept as they are.

**Timings:** launch to welcome about 8 seconds on a cold simulator (60 to 73 at big text and on the 16e, which
includes the simulator booting); Start writing to editor under 5 seconds; Press opens in about 4. Simulator times are
recorded, not compared.

## UX audit run 2, partial: run 47871908613 (main at 7c20c32), 2026-12-07

Big-text finished; Pro still running; small-phone cancelled by GitHub (runner capacity). Big-text confirms UX-1 fixed
(keyboard up; Return in the title moves to the poem) and found:

| # | Sev | Where | What a person sees | Fix | Status |
|---|---|---|---|---|---|
| UX-26 | 3 | Editor at Accessibility XXXL (big-text J2-04) | With a margin line and the press hint showing, the hint, the margin panel and a three-row bottom bar fill the screen: no room for the poem, and the title is cut off | Press hint hidden at accessibility sizes (Press stays in the toolbar); the poem keeps at least 200 points; margin panel capped at 130; the bottom bar becomes one row that scrolls sideways | Fixed on `feature/reasons-to-return`; confirm in walk run 3 |

**Test-side:** Discard was off screen at XXXL, which stopped the walk; it now taps Discard only when it's on screen.
The system's Options menu breaks "Line numbers" mid-word at XXXL; that menu is drawn by iOS (noted, not ours to fix).

## UX audit run 2, complete: run 47871908613 (main at 7c20c32), 2026-12-07

- **default-dark:** every check passed (J1 to J7, J9). UX-1 confirmed fixed.
- **default-light:** 51 checks passed. The 7 that failed are test-side: after searching for the Russian poem the walk's
  Cancel left the search active, so the Japanese, long-title and long-word poems weren't in the filtered list, and the
  next taps (Notebooks, Options) missed; the iOS 26 Form picker inside the Options menu isn't reachable by name
  ("Villanelle"). Both are fixed in the walk for run 3.
- **big-text:** found UX-26 (above), fixed in #11.
- **small-phone:** cancelled by GitHub (no Mac runner free). Covered in run 3.
- **Timings:** launch to welcome 8 to 9 seconds on a cold simulator; editor opens in about 5; the Press and Settings
  open in about 4.5; 310 poems load in about 10 seconds on a cold simulator, search typing 7.
- **Fixed and confirmed by pictures:** UX-1, UX-4, UX-5, UX-6, UX-10, UX-23, UX-24. Plum ink (#11) changes every
  screen's colors, so contrast and the remaining confirmations come from run 3.

## UX audit run 3, partial: run 47890444637 (main at e1cde1f, Plum ink), 2026-12-07

Pro iPhone finished (light, dark, Press looks); big-text and small-phone were cancelled by GitHub and rerun. Plum ink
reads well in light and dark on every screen walked; the new cards, toast and Press handle render as designed.

| # | Sev | Where | What a person sees | Fix | Status |
|---|---|---|---|---|---|
| UX-27 | 2 | Settings, Wastebasket, How it works (J6) | Section headers and notes ("The page", "Your poems" and the text under them) use iOS's default gray, too faint on Lineation's page color | Headers and notes set in the secondary text color (4.5:1 or better) | Fixed on `docs/walk-run-2` (#12); confirm in run 4 |

**Test-side:** Settings is now longer, so Restore purchases sits below the fold and the walk stopped trying to tap it;
the walk now scrolls to it first. Blush, the last style, sits past the edge of the style strip and needs a sideways
scroll in the walk.

**Known false alarms (checked on the pictures):** contrast on toolbar Read, Press and Close (Liquid Glass; also Read
and Press are disabled on an empty poem), on New poem (white on #17171A), and on the style labels over thumbnails.

## UX audit run 3, big-text rerun: run 47890444637 (main at e1cde1f), 2026-12-07

| # | Sev | Where | What a person sees | Fix | Status |
|---|---|---|---|---|---|
| UX-28 | 3 | Editor at Accessibility XXXL, typing (big-text J2-01) | With the keyboard up the title is cut off at the top and the poem's lines overlap the three-line status | Status hides while typing at accessibility sizes; the title keeps at most two lines; the poem's minimum shrinks while the keyboard is up | Fixed on `fix/xxxl-editor`; confirm in run 4 |
| UX-29 | 2 | Editor bottom bar at Accessibility XXXL (big-text J2-04) | Only Versions shows; Margin and Options are off the right edge with their words cut off | At accessibility sizes the bar is one full-width Options button; Versions and the margin are its first items (two buttons still broke "Op-tions" mid-word in the CoreFlow XXXL picture) | Fixed on `fix/run4-polish` |

**Test-side:** this rerun used the walk from before #12, so Restore purchases again stopped it. The keyboard check now
waits up to 3 seconds, since at XXXL the editor opens a little later. Small-phone was cancelled by GitHub again.

## UX audit run 4: run 47906985199 (main after #13), 2026-12-07

- **Pro iPhone (light, dark, Press looks):** all three tests completed with no stops; 51 checks passed. The 8 that
  failed are test-side (poems below the fold, the help row looked up by the wrong element type, the old Ochre cover
  name), fixed in #14 and this PR.
- **Small phone:** 22 passed; the 5 failures were the same test-side ones.
- **Big-text:** the simulator timed out launching the app (no checks ran); walk run 5 covers it.
- Plum ink holds AA on the new screens; remaining contrast flags are the known Liquid Glass false alarms.

| # | Sev | Where | What a person sees | Fix | Status |
|---|---|---|---|---|---|
| UX-30 | 2 | Unlock sheet (J6-02, J9-04) | The sheet opens half height, so its text and buttons run below the fold with no way to make it taller | The sheet can be pulled up to full height | Fixed on `fix/run4-polish` |
| UX-31 | 2 | Form guide and Scansion sections (C-02) | Section headings and the note use the system gray, just under AA on our page | Headings and notes in the secondary text color | Fixed on `fix/run4-polish` |

## UX audit run 5: run 47927558407 (main at ee413ab), 2026-12-07

- Pro iPhone: all three tests completed, 48 checks passed. Small phone: 22 passed. The remaining failures are
  test-side: the help-row lookup and poems below the fold still miss on these screens (the walk needs another pass).
- Big-text lost its connection to the simulator mid-walk (no app crash: CoreFlow's own XXXL test passes on the same
  code). UX-26 and UX-28 are confirmed fixed in CoreFlow's XXXL pictures from the PR #15 build: the title stays visible
  while typing and nothing overlaps. Those pictures also showed "Op-tions" breaking mid-word, so UX-29 was redone.
