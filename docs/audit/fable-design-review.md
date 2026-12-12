# Lineation: design review against the Apple Design Award bar

Reviewer: Fable, fresh eyes (had not seen the app, the earlier audit or the roadmap). 2026-12-11, commit 61f9a7d
(build 1009). Read-only. Opus checked finding I1 in the code: confirmed (`PoemTextView.swift` updateUIView sets
`v.text = text`, and joinLine sets `tv.text`, which clears UIKit's undo history).

Screenshot names refer to the audit walk and UI test pictures. `pro-light` means `pro--default-light-`.

## 1. Verdict

- **Today: no award, and not yet an editorial feature.** A careful, honest, well-built notebook with two original
  ideas (the Margin, and Versions with Play the drafts). It reads as competent rather than memorable.
- **The single thing in the way: the Press.** It is the one part the outside world sees, and it produces plain text
  on a tinted rectangle through a slider next to a thumbnail.
- Close behind: the writing page is gray on gray with stacked tip banners, and the home screen puts two cards above
  the writer's own poems.
- Foundations are unusually good: privacy stance, word buttons, VoiceOver line rotor, undo on every delete. The gap
  is craft and one signature moment, not concept.
- One correctness problem first: several editing actions wipe the system undo history (I1).

## 2. What already works

| What | Why it meets the bar | Where |
|---|---|---|
| The Margin, Kept lines, the weekly line that comes back with Let it rest | An original answer to cutting a line without losing it. The app's best idea | `pro-light-J2-03-line-in-margin`, `ci--light-54-kept-lines` |
| Versions: per-line Put back, restore saves current text first, Play the drafts | Treats revision as the heart of writing | `VersionsView.swift` |
| Honest, calm voice | "Counts, never comparisons." "Skipping a day changes nothing." | `ci--light-57`, `ci--light-33`, `ci--light-24` |
| Actions are words | Distinctive next to icon-heavy peers; Voice Control and VoiceOver work nearly free | Whole app |
| Accessibility groundwork | VoiceOver Lines rotor, adjustable press handle, layouts that restructure at large sizes | `PoemTextView.swift`, `PressView.swift`, `EditorView.swift` |
| Forgiving deletion | 30-day wastebasket with Undo, including notebooks | `pro-light-J3-05`, `ci--light-51` |
| Hanging indent done properly | Wraps keep the number, indent capped at large sizes, Newsreader optical size per point size | `PoemTextView.swift`, `Fonts.swift` |

## 3. Recommendations

Effort: S (hours), M (days), L (a week or more). Impact: 1 (polish) to 5 (changes the verdict).

### 3.1 Visual design

| # | What to change | Why | Effort | Impact |
|---|---|---|---|---|
| V1 | New app icon. Today: four navy bars and a red rule on cream, reads as a text-alignment glyph, colors from the Letterpress card, not Plum ink. Redraw around a line wrapping under itself with a hanging indent, plum on white; iOS 26 layered with dark and tinted variants | The icon is the first thing a juror sees | M | 5 |
| V2 | Put the poem on paper: writing area in `surface` (white / #191A1D) edge to edge; title, status, bars on `ground` | Gray on gray reads as a settings screen | S | 4 |
| V3 | Clear the bottom of All poems: New poem, search and "Stored on this iPhone only" collide; button covers card text while scrolling. Move New poem into the bottom bar, add bottom margin, drop the footer | Most visible flaw, on the home screen | S | 5 |
| V4 | One card above the poems, never two; cap near 120 pt | The writer's work should lead | S | 4 |
| V5 | One banner in the editor at a time (form bar, sound legend, press hint, gutter tip can stack three deep) | Chrome pushing the poem down breaks focus | S | 4 |
| V6 | Dark filled buttons: `accentFill` #3D1F4D on ground is 1.37:1. Use #8552A3 (3.4:1, 5.6:1 with white text) or light fill #D8C6EA with #17171A text | Control boundaries need 3:1; tokens.json claims 3.2 | S | 4 |
| V7 | Press cards use navy and red, not plum. Add a Plum house paper (white, plum ink, plum rule), ideally free or default | One identity inside, another outside looks unfinished | M | 4 |
| V8 | Press layout: center the preview at full width, tap for full screen with pinch to zoom; PDF preview text is unreadable | The preview is the product | M | 4 |
| V9 | Style thumbnails all look like the same smudge; show paper color with title and first line, or a large "Aa" | Thumbnails should show the difference | S | 3 |
| V10 | Welcome: four numbered text points and a 250 pt gap, no poem. Make a typeset poem the hero | Show the thing, then describe it | M | 4 |
| V11 | Corner radii: 14, 12, 10, 8, 6 plus capsules. Settle on 8 control, 12 card, capsule for system bars only | Consistent geometry | S | 2 |
| V12 | Delete is plum in swipes, red elsewhere. One treatment, not plum | Plum should mean poem, not danger | S | 2 |
| V13 | Notebook covers show only as a 6 pt band. Add a Notebooks sheet with each cover as a small book | A chosen cover deserves more | M | 3 |
| V14 | Year in poems with little data: hide zero stats, hide the row under three poems | Small numbers shown large read as judgment | S | 2 |
| V15 | Motion: nearly every transition is a 0.2 s fade. Add zoom from card to editor, toast slides up, margin slides in, per-line version changes; cross-fades under Reduce Motion | Motion that explains where things come from | M | 3 |

### 3.2 Typography

| # | What to change | Why | Effort | Impact |
|---|---|---|---|---|
| T1 | Pressed card typography: footer in Newsreader (name in small caps with light tracking, date in italic long form), real title contrast, hanging opening quotes, credit as a printer's mark | Where the app must beat a Notes screenshot | M | 5 |
| T2 | PDF page as a broadside: optically centered block, larger type for short poems; A4 by region | Today it looks like a word processor default | M | 4 |
| T3 | Paid typefaces: "Typewriter" is American Typewriter, "Sans" is the system font. Bundle two or three well-drawn open-license faces with true italics | People should see what they paid for | M | 4 |
| T4 | Poem size: design system says 20 pt at 1.35, code uses 17 pt with 4 pt spacing | The poem should be the most comfortable text | S | 3 |
| T5 | Line numbers every fifth line by default (every line as an option), aligned to the baseline | Printed poetry does this; removes the code-editor look | S | 4 |
| T6 | Label the syllable column ("syll. est." header or "≈") | Product rule: counts labeled as estimates wherever they appear | S | 3 |
| T7 | Non-English lines: Japanese shows "1" per line; show a dash or hide the column. Check right-to-left alignment | A wrong number is worse than none | S | 3 |
| T8 | Curly apostrophes and quotes everywhere ("THIS MORNING'S LINE" uses a straight one) | A typography app can't have typewriter apostrophes | S | 3 |
| T9 | At the largest size every line wraps into four or five rows. Add a "Poem text size" control in Options (see section 5) | Lineation disappears | M | 3 |
| T10 | Segmented controls and bar buttons don't scale; add the large content viewer, swap segments for wrapping chips at big sizes | Mixed 13 pt and 50 pt looks fitted, not designed | M | 3 |
| T11 | Long titles cut at four lines with no ellipsis | Silent truncation looks like a bug | S | 2 |
| T12 | tokens.json names Inter; code uses the system font | The system should describe the app | S | 1 |

### 3.3 Components and design system

| # | What to change | Why | Effort | Impact |
|---|---|---|---|---|
| C1 | Regenerate tokens.json from code and add a unit test that computes every contrast pair (table is wrong in several places; pressStyles lists 3 of 5; radii stale) | V6 slipped through because the table was wrong | S | 3 |
| C2 | One button family (Primary, Secondary, Quiet in two sizes) replacing five hand-built filled buttons | Consistency | S | 3 |
| C3 | "Kept" after keeping a version is a filled black button that does nothing; make it a label or "Remove keep" | A disabled control styled as primary misleads | S | 2 |
| C4 | Toast covers New poem and floats mid-list; anchor above the bottom bar, slide in, swipe to dismiss, stay while VoiceOver is on it | Undo should never hide a control or vanish first | S | 3 |
| C5 | New notebook uses a system alert that clips at big sizes; use the Edit notebook sheet (name, description, cover in one step) | Fixes clipping, shortens the journey | S | 3 |
| C6 | Two editor bar styles (keyboard up and down); one style, stable order | Looks like two apps | M | 3 |
| C7 | Options has eleven mixed items; split into View and Poem; syllable correction moves to tapping the count | Good features go unseen in long menus | S | 3 |
| C8 | Remove the first-press setup sheet; open on the preview, tap the footer to add a name | The first press is the moment of delight | S | 4 |
| C9 | Empty notebook, filter and search states get the same treatment as the first-run empty state | Classic jury check | S | 2 |
| C10 | Margin panel is a fixed 175 pt slab; size to content, cap at a third of free height, collapse while typing | The best feature should feel light | S | 3 |
| C11 | Unlock sheet: show the writer's own poem on each locked paper in a pager, price on the button | Their own words are the strongest, honest sales argument | M | 4 |
| C12 | Version diff lists removed lines at the bottom; show them in place | Don't make the writer reassemble it | M | 3 |
| C13 | Reading view: fade the bar after two seconds, tap to restore; keep a VoiceOver word button | Reading should be the calmest screen | S | 2 |
| C14 | Notebook title style differs between notebooks | Visible inconsistency | S | 1 |

### 3.4 Text and voice

| # | Where | Now | Change to |
|---|---|---|---|
| X1 | Whole app | style, paper, card, page used for the same things | **Paper** (color style), **typeface**, **page** (output). Never "card" or "style" |
| X2 | Whole app | "Kept" means three things | Filter: "Margin lines". Versions keep "Keep this version". Welcome: "Every draft is saved" |
| X3 | Welcome | "Long lines wrap with a hanging indent. Nothing reflows." | "A long line wraps under itself, indented. Nothing is rearranged." |
| X4 | Gutter tip | "The left numbers count lines; the right ones estimate syllables." | "Left: line numbers. Right: syllables, estimated." |
| X5 | Press hint | "Happy with it? Press it into a page you can share." | "When it's ready, press it into a page." |
| X6 | Editor status | "… · Saved on this iPhone" always | Show "Saved" for three seconds after a change |
| X7 | Editor bar | "Margin 1" | "Margin · 1 line" |
| X8 | Margin header | "Lines you moved out of the poem" | "Set aside, not deleted" |
| X9 | Options | "Scansion and line details" | "Scansion" |
| X10 | Options / Settings | "How the tools work" / "How Lineation works" | "How Lineation works" in both |
| X11 | Press toggles | "Show my name", "Show the date first written", "Show “Pressed with Lineation”" | Header "On the page"; rows "My name", "Date first written", "“Pressed with Lineation”" |
| X12 | Press | "This is the example poem, so its cards show no name or date." | "The example poem is pressed without a name or date." |
| X13 | Press | "Unlock Letterpress" | "Unlock all papers" |
| X14 | All poems | "Stored on this iPhone only" on every list | Remove from the list; keep on Welcome and Settings |
| X15 | Unlock sheet | Long list of styles and resolution | "One purchase, yours for good: four more papers and two more typefaces. Writing, versions, export and the Plain paper are always free." |
| X16 | Unlock sheet | "The unlock isn't available yet." | "The App Store can't be reached right now. Plain works in every format." |
| X17 | Morning card | "THIS MORNING'S LINE" (shown all day) | "TODAY’S LINE" |
| X18 | Morning card | "Christina Rossetti, 1862 · public domain" | "Christina Rossetti, 1862"; explain sourcing once in How Lineation works |
| X19 | Morning card | "Begin a poem from it" | "Start from this line" |
| X20 | Empty notebook | "This notebook is empty. New poems you write here go in it." | "Nothing in this notebook yet. A poem you start here stays here." |
| X21 | Wastebasket | "Delete these now…" | "Empty the wastebasket…" |
| X22 | Settings | "Export notebook as text" | "Export all poems as text" |
| X23 | Settings footer | "…; Dark Mode always wins." | "In Dark Mode the page stays dark." (or remove with I12) |
| X24 | Settings | "Name on pressed cards" | "Name on pressed pages" |
| X25 | Reading | "From the start", "Show all" | "Read again", "Show the whole poem" |
| X26 | Scansion | "No regular meter found" | "No regular meter" |
| X27 | Year in poems | "Your year in poems" and "The Year in Lines" | One name: "The Year in Lines" |
| X28 | Press, Settings | "All styles are unlocked in this development build." | Confirm it can never show in a release build |

### 3.5 Interaction and mechanics

| # | What to change | Why | Effort | Impact |
|---|---|---|---|---|
| I1 | **Undo is broken by four actions** (Join line, Move to margin, Put back, rhyme replace) because they set the text view's text directly. Apply them through the text view's replace call so each is one undoable step | A defect in the core writing loop | M | 5 |
| I2 | Make pressing the signature moment: press and hold (or pull) the page itself; it settles, shadow tightens, ink deepens, haptics grow firmer to one solid tap; then "Save to Photos", "Copy", "Share". Keep Share and the VoiceOver action; cross-fade under Reduce Motion | Award winners have one interaction people show friends | L | 5 |
| I3 | After a press, the page settles into the poem's card; keep pressed pages as thumbnails so the Pressed filter becomes a gallery | Finishing deserves acknowledgment; a gallery gives a reason to return | M | 4 |
| I4 | Drag a line by its number to reorder; swipe left from its number to the Margin; word items and VoiceOver actions "Move line up/down", "Move to margin" | The line is the app's unit | L | 5 |
| I5 | Put back returns a line to where it was, not the end of the poem | Wrong place means doing the work twice | M | 4 |
| I6 | Play the drafts per line: kept lines hold, new lines fade in, cut lines strike and close up | Second signature moment; data exists | M | 4 |
| I7 | Small haptic set: line to margin, put back, keep version, line hits the form's target | Consistent haptic vocabulary | S | 3 |
| I8 | Make the gutter live: tap a count to correct it, tap a number to select the line | Visible things that can't be tapped | M | 3 |
| I9 | Zoom transition from poem card to editor | Connects list and page | S | 3 |
| I10 | Plain-word Done instead of the filled plum pill | Nothing louder than the poem | S | 2 |
| I11 | Reading line by line: add Previous line; slow the reveal to about 0.35 s | A pace tool needs both directions | S | 2 |
| I12 | Paper through the day is barely visible and drops border contrast to 2.76:1 at night; remove or make it noticeable | Invisible features cost without benefit | S | 2 |
| I13 | Poem long-press menu: add Press and Duplicate; preview the whole poem | Main output reachable from the list | S | 2 |

### 3.6 User journey

| # | What to change | Why | Effort | Impact |
|---|---|---|---|---|
| J1 | Show a pressed poem on Welcome; open the example in Reading view with "Press it" | The strongest feature in the first ten seconds | M | 4 |
| J2 | New poem starts on the first line, not the title | Most poems are titled last | S | 4 |
| J3 | Four notes in the first minute; cut to two (gutter tip, later one Margin note) | Teach the one new thing | S | 3 |
| J4 | Press hint at two lines; show it on return to a poem of four or more lines, or not at all | Feels like a push | S | 2 |
| J5 | After the first deleted line, once: "Not sure about a line? Set it aside in the Margin instead." | The best idea is the most hidden | S | 4 |
| J6 | Import: "Add poems" in Settings, paste or pick text files, editable first-written date | Arriving with existing work is where new users give up | M | 4 |
| J7 | Lock Screen and Control Center "Start a poem" control, small widget; mark the last poem "Continue" | Pocket to first word | M | 4 |
| J8 | First time a second version exists: "Earlier version saved. See Versions." once | Remove fear of editing early | S | 3 |
| J9 | Save to Photos and Copy as word buttons beside Share | Fewer steps | S | 3 |
| J10 | "Last exported: never" beside export; export one file per poem with versions | Private-first must include not losing work | M | 3 |

### 3.7 Accessibility

| # | What to change | Why | Effort | Impact |
|---|---|---|---|---|
| A1 | Dark filled button contrast (V6) | Fails 3:1 | S | 4 |
| A2 | Control outlines on the night paper: 2.76:1; darken to about #7A7C82 or remove the steps | Below 3:1 | S | 2 |
| A3 | Support Increase Contrast and Reduce Transparency (card edges are 1.2:1) | Expected of a nominee | M | 3 |
| A4 | Largest sizes: poem scrolls under the title with a hard cut; New poem and search cover a fifth of the list; Welcome buttons leave room for 1.5 points; press preview can't grow or zoom | Finishes work the app clearly started | M | 3 |
| A5 | VoiceOver "Read from here": line by line with a pause at each break and a longer one at stanzas | A blind poet should hear the line breaks | M | 4 |
| A6 | Margin and Kept rows as one VoiceOver element with two actions | Fewer swipes | S | 2 |
| A7 | Free sans option for the editor | Some readers with dyslexia or low vision need it; access, not decoration | S | 3 |
| A8 | Say once that syllables, rhymes and scansion are English only; hide them where they can't work | Tools giving wrong answers exclude people | S | 2 |
| A9 | Keyboard shortcuts: Command-Return stanza break, Command-Shift-M margin, Command-P Press | Keyboard and Switch Control users | S | 2 |
| A10 | One motion helper that returns a cross-fade under Reduce Motion | Keeps the promise as motion is added | S | 2 |

## 4. The award plan, in order

1. Fix undo (I1).
2. Rebuild the Press output (T1, T2, T3, V7).
3. Make pressing a moment and give it an ending (I2, I3, C8, J9).
4. Let the writer handle lines directly (I4, I5, J5).
5. Put the poem on paper and clear the editor (V2, V5, C6, C7, I10, T4, T5).
6. Repair the home screen (V3, V4, C4).
7. New icon in Plum ink (V1).
8. First run that shows the result (V10, J1, J2, J3).
9. Play the drafts line by line, plus motion and haptics as a system (I6, V15, I7, I9, A10).
10. Inclusion that stands out (A1, A3, A4, A5, A7, T9, T7).

Cheap in the same pass: terminology (X1, X2), curly apostrophes (T8), tokens with a contrast test (C1), import (J6),
Lock Screen control (J7).

## 5. Constraints the reviewer would challenge

| Constraint | Challenge |
|---|---|
| Text grows to the largest size, applied to the poem | Keep it for UI text; add a writer-chosen "Poem text size" that defaults to the system size, so line breaks stay visible |
| Never charge for export vs. paid full resolution | Free images export at 2x, paid at 3x. Make full resolution free; sell papers and typefaces only |
| Bundled lines labeled public domain | True in the US only for Eliot, Frost, Hughes, Sandburg, Williams; narrow the set or the claim (matches the rule approved 2026-12-08) |
| Everything stays on the phone | Keep it; it raises the bar for import and export (J6, J10) |
