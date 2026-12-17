# Lineation design system (0.3.0)

The look is Plum ink (chosen 2026-12-07): clean graphite neutrals, plum filled buttons, and plum as the color the
poems are written in, like a fountain pen. Poems are set in a serif; the app around them uses the system sans. Shapes
are a little square and small labels are tracked capitals. Values live in [tokens.json](tokens.json). Mockups: the
[ideas and palettes canvas](https://claude.ai/artifact/RXJ51AwePjv29ZazghvtC4) (board H). 0.3.0 (2026-12-12) follows
the fresh-eyes design review in docs/audit/fable-design-review.md.

## Rules

- Line breaks are the writer's. Never reflow a poem. A wrapped line gets a hanging indent of 1.2em and keeps its line
  number.
- Poems are set in Newsreader (Open Font License, bundled). Pressed pages can also use Libre Caslon Text and Courier
  Prime (both Open Font License, bundled) or the system sans. The interface uses the system font, which scales with
  Dynamic Type.
- The poem sits on paper: the writing page is the surface color, edge to edge, under the title.
- One accent color, plum, for accent text, card edges and selected marks; the poems are set in plum ink. Filled
  filled buttons are plum in both modes (deep plum by day, mid plum at night). Color is never the only signal. No browns. Destructive actions
  are system red, never plum.
- One note above the poem at a time, and one card above the poem list at a time.
- Notebook covers use six muted tones (Stone, Slate, Moss, Sea, Plum, Ink, in `NotebookCover`). They're decoration,
  never a control, and always shown with the notebook's name.
- Actions are words. An icon-only control has a word alternative and a VoiceOver label.
- No guilt mechanics: no streaks, nagging or counts of days missed. Small counts are not shown large.
- Text grows to the largest Dynamic Type size without clipping. Targets are at least 44 by 44 points. The poem's own
  size can also be set apart from the system size, so lines stay readable at the largest sizes.
  One exception, from artboard 1 (approved 2026-12-16): the writing page itself grows to the first accessibility
  size and stops, so a ten-syllable line keeps to about two rows; Reading, the Press and every other screen grow
  fully. A writer who wants the poem larger sets its size in View.
- Light and dark both follow the system. Contrast is checked to WCAG AA: tokens.json lists the pairs, and a unit test
  computes them from the app's own colors.
- Reduce Motion: transitions cross-fade with no movement.
- Typography in the app's own words: curly quotes and apostrophes, never straight ones.

## Colors

| Role | Light | Dark | Use |
|---|---|---|---|
| ground | #F6F6F6 (steps through the day) | #0E0F11 | Page background |
| surface | #FFFFFF | #191A1D | Cards, sheets, the writing page |
| groundDeep | #EBEBED | #08090B | Behind the Press preview |
| text | #111214 | #EDEDEF | Interface text and titles |
| poemInk | #4A1C5C | #D8C6EA | The poems themselves |
| textSecondary | #5D5F64 | #A2A4AA | Labels, dates, counts |
| rule | #E3E3E5 | #2A2B2F | Dividers only, never a control edge |
| controlBorder | #7A7C82 | #6E7076 | Unselected control outlines (3:1 or better on every paper step) |
| accent | #4F2463 | #A891D6 | Plum: accent text, card edges, selected marks |
| accentFill | #4F2463 | #8552A3 | Filled buttons with white text (3:1 against page and cards) |
| highlight | #EDE4F2 | #3A2A45 | Added text in Versions, always with a + mark |
| warning | #8A5A00 | #E0A64A | The one warning color, always with words |

With Increase Contrast on: textSecondary #3F4146 / #C4C6CC, rule #9A9CA1 / #6E7076, controlBorder #4A4C52 / #A2A4AA.

## Type

| Style | Font | Size | Dynamic Type |
|---|---|---|---|
| Large title | Newsreader 500 | 34 | largeTitle |
| Poem title | Newsreader 500 | 28 | title |
| Poem line | Newsreader 400, line spacing 0.35em | 20 | body (or a fixed size the writer picks) |
| First line (Notebook) | Newsreader italic | 17 | callout |
| Body | System 400 | 17 | body |
| Button | System 600 | 17 | headline |
| Label | System 500 | 13 | footnote |
| Gutter (line numbers, syllables) | System monospaced digits | 12 | caption1, capped at 20 |

## Components

Each component has default, pressed, disabled and focused states, at least 44 by 44 points. Corners: 10 for controls
and buttons, 12 for cards, 2 for a sheet of paper (pressed-page previews); system bars keep their own shapes. Content
sits 20 points from the screen edge. One filled button per screen. Section labels are sentence case, footnote,
semibold, secondary; tracked capitals appear only on pressed pages. Motion: a spring (response 0.35, damping 0.86)
for movement and a 0.2-second ease-out for quick changes; Reduce Motion cross-fades.

- **Primary button:** accentFill, white text, radius 10. VoiceOver: its word, trait button.
- **Secondary button:** transparent, controlBorder outline, text color, radius 10.
- **Filter chip:** radius 10; selected is text-color fill with ground text; unselected is a controlBorder outline.
  VoiceOver: "[name], selected" or "[name]". Chips wrap onto more rows at large sizes; the Press uses them in place of
  segmented controls.
- **Poem lines:** wherever a poem line shows (editor, Versions, cards, the hold preview, the Margin), a line that
  wraps continues indented under itself. Never cut mid-word.
- **Poem card (Notebook):** surface fill, 1-point rule border, radius 12; title, the first line in the serif (two
  rows at most, hanging indent), a meta line. Grouped under month headers. Swipe right to Read. Holding a card shows
  the whole poem, with Read, Move to (a submenu of notebooks), Copy text, Press, Duplicate and Delete.
- **Bottom bar (All poems):** a search field you can see (it also finds margin lines) beside New poem.
- **New poem:** one component everywhere: a filled capsule that grows with the text size.
- **Top card:** at most one above the list (The Year in Lines in December, a margin line coming back, or today's
  line); a 3-point plum edge. Its actions are words (the main one in plum, semibold), never a second filled button.
- **Epigraph:** a poem started from Today's line shows that line above the poem in quiet italic with the poet's
  name and Hide. It never enters the poem, the Margin or a pressed page.
- **Empty state:** one line in the serif, one sentence, and an action where one helps.
- **Toast:** dark strip above the bottom bar with one word action; slides up, swipe down to dismiss, stays while
  VoiceOver is on.
- **Editor line:** line number (every fifth line by default, or every line), the line (hanging indent), syllable
  estimate marked "≈" (a dash for lines in other scripts). VoiceOver: "Line [n], about [count] syllables".
- **Editor gutters:** 30 points for line numbers and 38 for estimated counts at the default size, so a ten-syllable
  line fits on one row. At accessibility sizes both are off by default and the status line shows "Line n · about N
  syllables (estimate)".
- **Editor status line:** the notebook name in plum (tap to move the poem), then the counts. Saving is silent; the
  first time an earlier version is saved, a toast says so once, with See.
- **Editor notes:** one at a time. A form's bar ("Sonnet · 6 of 14", Guide) comes first; tips wait.
- **Editor bar:** equal-width capsules on frosted material: Versions, Craft (form, rhyme letters, sound patterns,
  scansion, correct a count) and View (numbers, counts, size, typeface), plus Margin when it holds lines. At
  accessibility sizes, one full-width Options button holds all of it.
- **Keyboard bar:** Set aside, Rhymes, More (move up, move down, join with next line, breath mark, stanza break,
  undo), Margin · n when the Margin is closed, Done as a plain word. Set aside lifts the line and drifts it toward
  the Margin.
- **Rhymes:** chips for Rhymes, Near rhymes, Sound-alikes. Tapping a word offers Replace and Copy; nothing changes
  until Replace. A word with no stress looks up the line's last word instead.
- **Margin:** surface panel sized to its lines, a third of the screen at most, one row while typing. "Set aside, not
  deleted". Put back returns a line after the line where the writer is working.
- **Version card:** surface fill, radius 12, version name and date, a change preview using strikethrough for removed
  and highlight for added text, and a one-line summary. Keep is a word in the card's header (Kept, in plum, when
  kept). Restore needs no confirmation: the current text is saved first, and a toast offers Undo.
- **Pressed page:** title (semibold), the poem with stanza gaps and hanging indents, opening quotation marks hung
  into the margin, then a short rule, the writer's name in spaced capitals and "First written [date]" in italic, all
  as one centered block a little above center (a broadside). The credit is a small capitals mark at the foot. Story 22,
  Square 18 points at most; a short poem on a PDF page is set at 20 points, a long one at 15. PDF pages are Letter
  or A4 by region. Images export at full resolution for everyone.
- **Press:** the page centered and large (300 points wide). Hold it to press: it settles, the ink rises, a firm tap
  lands, the page rests 0.4 seconds, then Share rises. Swipe it to change paper; its name and a dot per paper sit
  under it. "Hold the page to press it" shows until the first press. Tap for full screen with pinch to zoom. Copy
  and Share at the bottom. Papers also shown as swatches right under the page (paper color, "Aa" in its ink and the
  chosen typeface, its rule).
- **Papers:** Plum (house paper) and Plain are free; Letterpress, Night, Sea and Blush come with the unlock.
  **Typefaces:** Newsreader (free), Caslon, Typewriter, Sans.
- **Unlock:** the writer's own poem on each paper the unlock adds, in a pager, then one sentence and the price.
- **Rhyme letters:** a letter beside each line; lines that rhyme share a bold, colored letter (six colors, each with a
  dark-mode pair). The letter is the signal; color only groups.
- **Sound patterns:** words sharing a first sound are underlined in accent; words sharing a stressed vowel are shaded
  with highlight, with a one-line key.
- **Breath mark:** the caesura character (U+2016), shown in the secondary color in the editor and on pages.
- **Reading:** the poem alone; the bar fades after two seconds and returns on a tap (it stays with VoiceOver).
  Line by line has Next and Previous; the left third of the page steps back.

## Icon and brand

- App icon: "Hanging line" (option A, chosen 2026-12-12): plum lines on white paper, each long line wrapping under
  itself with a hanging indent. Dark (light plum on near-black) and tinted versions. Source SVGs in
  `docs/design-system/icon/`.
- No known characters, logos or brands that aren't Lineation's own.
