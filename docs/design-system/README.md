# Lineation design system (0.1.0)

The look is a letterpress page: warm paper, dark blue-gray ink, one printer's red. Poems are set in a serif; the app
around them uses a plain sans. Values live in [tokens.json](tokens.json). The approved mockup is the
[design canvas](https://claude.ai/artifact/QVSRpxoFRRbj9cu8xLwKEp) (approved 2026-11-21).

## Rules

- Line breaks are the writer's. Never reflow a poem. A wrapped line gets a hanging indent of 1.2em and keeps its line
  number.
- Poems and pressed cards are set in Newsreader (Open Font License, bundled). The interface uses the system font, which scales with Dynamic Type.
- One accent color, printer's red, for primary actions and the rule on pressed cards. Color is never the only signal.
- Notebook covers use six muted cloth tones (Linen, Slate, Moss, Ochre, Plum, Ink, in `NotebookCover`). They're
  decoration, never a control, and always shown with the notebook's name.
- Actions are words. An icon-only control has a word alternative and a VoiceOver label.
- No guilt mechanics: no streaks, nagging or counts of days missed.
- Text grows to the largest Dynamic Type size without clipping. Targets are at least 44 by 44 points.
- Light and dark both follow the system. Contrast is checked to WCAG AA (values in tokens.json).
- Reduce Motion: transitions cross-fade with no movement.

## Colors

| Role | Light | Dark | Use |
|---|---|---|---|
| ground | #F6F3EC | #161A22 | Page background |
| surface | #FFFFFF | #1F2430 | Cards, sheets |
| groundDeep | #ECE7DC | #10131A | Behind the Press preview |
| text | #1F2430 | #ECE6D8 | Poem and primary text (14:1) |
| textSecondary | #5E6472 | #A7ADB8 | Labels, dates, counts (4.8:1 or better) |
| rule | #DDD7CA | #2E3442 | Dividers only, never a control edge |
| controlBorder | #8A8478 | #6B7280 | Unselected control outlines (3.3:1 or better) |
| accent | #B3261E | #E8675C | Accent text, toggles, Press rule (5.4:1 or better) |
| accentFill | #B3261E | #C0392B | Filled buttons with white text (5.4:1 or better) |
| highlight | #F3D9D6 | #4A2522 | Added text in Versions, always paired with a strikethrough or label |
| warning | #8A5A00 | #E0A64A | The one warning color, always with words |

## Type

| Style | Font | Size | Dynamic Type |
|---|---|---|---|
| Large title | Newsreader 500 | 34 | largeTitle |
| Poem title | Newsreader 500 | 24 | title2 |
| Poem line | Newsreader 400, line height 1.35 | 20 | body |
| First line (Notebook) | Newsreader italic | 17 | callout |
| Body | Inter 400 | 16 | body |
| Button | Inter 600 | 16 | headline |
| Label | Inter 500 | 13 | footnote |
| Gutter (line numbers, syllables) | Inter 400 | 12 | caption1 |

## Components

Each component has default, pressed, disabled and focused states, at least 44 by 44 points.

- **Primary button:** accentFill, white text, radius 22. VoiceOver: its word, trait button.
- **Secondary button:** transparent, controlBorder outline, text color, radius 22.
- **Filter chip:** radius 18; selected is text-color fill with ground text; unselected is a controlBorder outline.
  VoiceOver: "[name], selected" or "[name]".
- **Poem row:** title (poem title style), first line (italic), meta line (label style: lines, versions, Pressed or
  Draft). The whole row is one button. VoiceOver reads title, first line, then meta.
- **Editor line:** three columns: line number (gutter, right-aligned), the line (poem line, hanging indent), syllable
  count (gutter). VoiceOver: "Line [n], [text], about [count] syllables".
- **Stanza divider:** rule lines either side of the word "Stanza" (label style). VoiceOver: "Stanza break".
- **Ghost line:** a cut line in the side margin in textSecondary. Drag back or use the action "Put back".
- **Version card:** surface fill, radius 14, version name and date, a change preview using strikethrough for removed
  and highlight for added text, and a one-line summary.
- **Press option:** a grid of three choices per section (style, format); the selected one has a 2-point text-color
  border and the selected trait.
- **Pressed card:** poem title, lines with stanza gaps and hanging indents, a 2-point accent rule, the writer's name and
  "First written [date]", optional "Pressed with Lineation" credit line.

- **Welcome:** large serif wordmark, italic one-line description, a short red rule, four numbered points (numbers in
  accent serif), primary "Start writing" and a text button for the example.
- **Poem card (Notebook):** surface fill, 1-point rule border, radius 14; title, the first two lines in the serif, a
  meta line (date, lines, Pressed). Grouped under month headers.
- **Floating New poem:** accentFill capsule with icon and words, 52 points tall, centered above the bottom edge.
- **Keyboard bar:** Stanza break, Line to margin, Done, above the keyboard.
- **Style strip (Press):** each style as a small square copy of the real card; the selected one has a 3-point accent
  ring and a semibold label; locked styles show a lock with a VoiceOver label.
- **Pressed card layout:** poem as large as fits (Story 22, Square 18, PDF 15 points), set 40% down the spare space on
  images and at the top on PDF pages.

- **Rhyme letters:** a letter beside each line; lines that rhyme share a bold, colored letter (six colors, each with a
  dark-mode pair). The letter is the signal; color only groups.
- **Sound patterns:** words sharing a first sound are underlined in accent; words sharing a stressed vowel are shaded
  with highlight. A legend sits under the status line. Small words are ignored.
- **Breath mark:** the caesura character (U+2016), shown in the secondary color in the editor and on cards.
- **Press styles:** Letterpress, Night, Plain (free), Sea, Blush. **Typefaces:** Newsreader (free), Typewriter, Sans.

## Icon and brand

- App icon: to be designed on the canvas with options; Graham picks. Source kept in `docs/design-system/icon/`.
- No known characters, logos or brands that aren't Lineation's own.
