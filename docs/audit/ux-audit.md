# Lineation UI/UX audit

Follows playbook 1.5.0 `standards/ux-audit.md`, with the first-use lens from `standards/first-use-audit.md` (where a
brand-new person gets stuck). Findings are in [findings.md](findings.md) as UX-n.

The walk is `App/LineationUITests/AuditUITests.swift`. It runs only by hand: `build.yml` dispatched with `audit` on
(three jobs: Pro iPhone in light, dark and the Press looks; Pro iPhone at Accessibility XXXL; the smallest iPhone).
It uploads and deploys nothing. Normal PR builds skip it.

## 1. Workflow map

Every place a person can be, and every way between them.

```mermaid
flowchart TD
  W[Welcome - full screen, first launch only] -->|Start writing| E
  W -->|See an example poem first| EX[Editor: example poem]
  N[Notebook: All poems or one notebook] -->|New poem| E[Editor]
  N -->|tap a card| E
  N -->|Add the example poem, empty page only| EX
  N -->|Settings| S[Settings sheet]
  N -->|Notebooks menu| NM{{Notebooks menu}}
  NM --> NA[[New / Rename notebook alert]]
  NM --> ND[[Delete notebook dialog]]
  N -->|swipe or long-press a card| PD[[Delete poem dialog]]
  N -->|Move| MV[[Move to notebook dialog]]
  MV -->|New notebook...| NA
  E -->|Press| P[Press sheet]
  E -->|N versions| V[Versions screen]
  E -->|Options menu| OM{{Options menu}}
  OM --> SC[Scansion sheet]
  OM --> FG[Form guide sheet]
  OM --> FX[Syllable counts sheet]
  E -->|form bar Guide| FG
  E -->|keyboard Rhymes, or select a word then Rhymes and sounds| WS[Rhymes sheet]
  E -->|keyboard More| KM{{Breath mark / Join with next line / Move line to margin}}
  KM --> MG[Margin panel in the editor]
  V --> RD[[Restore version dialog]]
  P -->|Share| SH[(System share sheet)]
  P -->|locked style or typeface, Unlock| U[Unlock sheet]
  P --> ER[[Couldn't make the file alert]]
  S -->|Export notebook as text| SH
  S -->|Unlock every style and typeface| U
  S --> LI[License sheets x2]
  S -->|Privacy policy / Help and support| SF[(Safari)]
```

### Screens and sheets

| Place | Kind | Reached from | Leaves by | Walk step |
|---|---|---|---|---|
| Welcome | Full-screen cover, first launch | App start | Start writing; See an example poem first | J1-01 |
| Notebook, empty page | Screen | First launch after leaving a blank poem; all poems deleted | New poem; Add the example poem; Settings; Notebooks | J7-03 |
| Notebook, list | Screen (filters, search, months) | Home | Card; New poem; Settings; Notebooks menu | J2-10, J8-01 |
| Editor | Pushed screen | New poem, a card, example | Back (saves a version); Press; Versions | J1-02, J2-01..06 |
| Margin panel | Panel inside the editor | More, Move line to margin | Put back; Discard; Margin chip | J2-03, J3-01 |
| Versions | Pushed screen | Versions chip | Back | J2-07, J7-02 |
| Press | Sheet | Press button; press hint | Close; Share | J2-08, J9-02, J8-06 |
| Unlock | Sheet, medium height | Press with a locked look; Settings | Swipe down; after a purchase | J6-02, J9-04 |
| Rhymes | Sheet, medium or large | Keyboard Rhymes; edit menu Rhymes and sounds | Close; tap a word (puts it in) | craft walk |
| Scansion | Sheet | Options | Done | C-04 |
| Form guide | Sheet | Options, Form; form bar | Done | C-02 |
| Syllable counts | Sheet | Options, Correct a syllable count | Done | C-05 |
| Settings | Sheet | Notebook, Settings | Done | J6-01, J6-05 |
| License text | Sheet over Settings | Acknowledgements rows | Done | J6-06 |

### Menus, dialogs and alerts

| Surface | Kind | Words | Destructive? | Walk step |
|---|---|---|---|---|
| Notebooks menu | Menu | All poems, each notebook, New notebook..., Rename this notebook..., Delete this notebook... | Delete asks | J4-02 |
| New or Rename notebook | Alert with a field | "Keep a separate notebook of poems, like a collection or a season." Create / Rename, Cancel | No | J4-03 |
| Delete notebook | Confirmation dialog | "Its poems aren't deleted. They stay in All poems." | Asks | J3-05 |
| Move to | Confirmation dialog | Each notebook, No notebook, New notebook..., Cancel | No | J4-01 |
| Delete poem | Confirmation dialog | "This can't be undone. Export your notebook in Settings first if you want a copy." | Asks, no Undo | J3-03 |
| Poem card swipe and long-press | Swipe actions, context menu | Delete, Move / Move to a notebook, Delete | Delete asks | J3-02, J3-04 |
| Options | Menu | Show: four toggles; Scansion and line details; Form; Notebook; Correct a syllable count; Keep this version | No | J2-05 |
| Keyboard bar | Toolbar | Stanza, Rhymes, More, Done | No | J2-01 |
| More | Menu | Breath mark, Join with next line, Move line to margin | No | J2-02 |
| Edit menu | System menu, one word selected | Rhymes and sounds, then the system actions | No | craft walk |
| Restore version | Confirmation dialog | "Your current text is saved as a version first, so nothing is lost." | Safe | not walked (needs two versions) |
| Couldn't make the file | Alert | "Something went wrong writing the file. Try again." | No | code only |

### Passing messages (the app's toasts)

Lineation has no toasts, banners or notifications. Short messages live in place:

| Message | Where | How long | Read by VoiceOver? |
|---|---|---|---|
| "Version kept" | Editor status line | 2 seconds | No (UX-6) |
| "Saved" | Editor status line | Once a version exists | When focused |
| "Start with a line. Return starts the next one." | Editor status line, empty poem | Until there's a line | When focused |
| Press hint "Happy with it? Press it into a page you can share." | Editor, 2 lines or more, keyboard down | Until Press or Not now | Yes |
| Too long for this format, with Use PDF page | Press | While it doesn't fit | Yes |
| Unlock messages (not available yet; didn't go through, you weren't charged; restored; none found) | Unlock sheet, Settings footer | Until the sheet closes | When focused |
| Empty-list lines (nothing here yet; this notebook is empty; no poems match) | Notebook list | While true | Yes |

### System surfaces

Share sheet (Press and Export), Safari (Privacy policy, Help and support), the App Store purchase sheet. The app sends
no notifications and has no widgets, Shortcuts, Lock Screen or share extension.

## 2. Journeys

| # | Journey | Person | Steps | Pass condition | Target cost |
|---|---|---|---|---|---|
| J1 | First run | Never seen it | Welcome, Start writing, title, first lines | Knows where to type within 3 seconds; the poem is kept | 2 taps to typing |
| J2 | Core loop | Writing a poem over a sitting | Type, stanza, move a line to the margin, keep a version, Versions, Press, back | Every action says what it did | Press and share in 3 taps |
| J3 | Removing | Tidying up | Delete a poem, a notebook, a margin line | Each asks first or offers Undo | 3 taps with the confirm |
| J4 | Creating | Starting a notebook | Notebooks, New notebook, name, Create; move a poem | The notebook shows, empty, with a line saying what goes in it | 4 taps |
| J5 | Finding | Looking for an old poem | Search, filters, notebooks | Found, or told nothing matches | 2 taps and the query |
| J6 | Settings | Checking options | Every row opens and comes back | No dead ends | 1 tap a row |
| J7 | Empty states | First week | Blank notebook, empty notebook, empty filter, no match, no versions | Each says what goes there and how | 0 |
| J8 | Heavy and odd data | Long-time writer | 310 poems, long title, 57-letter word, Spanish, Japanese, Arabic, Russian, emoji, a bare address, untitled, a 140-line poem | Nothing clips, overlaps or slows | as J2 |
| J9 | Free versus paid | Hasn't bought | Press, pick Letterpress, Unlock, Restore | Opens the purchase sheet, never a dead end; Restore findable | 2 taps to the sheet |
| J10 | Coming back after two weeks | Returning writer | Not applicable: nothing in Lineation changes with time. Version timing is unit-tested (`VersionPolicy`) | n/a | n/a |
| J11 | Learning how it works | Curious writer | Look for help or how-to inside the app | An in-app answer for every tool | 2 taps |
| J12 | A refused save | Phone full, file can't be written | Press Share, Export | Told what happened and what to do | n/a |
| C | Craft tools | Working on form | Form, Guide, Arrange, Scansion, Correct a count | Rewrites can be undone | 3 taps |

## 3. Configs

| Config | Device | Look | Text | Journeys |
|---|---|---|---|---|
| default-light | iPhone 17 Pro (16 Pro if absent) | Light | Default | All |
| default-dark | iPhone 17 Pro | Dark | Default | J1 to J7, J9 |
| alt-look | iPhone 17 Pro | Each Press style (Letterpress, Night, Plain, Sea, Blush), format and typeface | Default | Press |
| big-text | iPhone 17 Pro | Light | Accessibility XXXL | J1 to J9 |
| small-phone | iPhone SE, else 16e or 17e | Light | Default | J1 to J6, J8, J9 |
| ipad | n/a | | | Lineation is iPhone only |

The app's own screens have two looks, light and dark, following the system. The Press styles are the only alternate
looks, and they apply to the card, so alt-look walks the Press.

## 4. Demo mode

Debug builds only (`App/Lineation/App/DemoData.swift`, inside `#if DEBUG`): `-LNInMemory YES` keeps everything in
memory; `-LNDemoData heavy` seeds the heavy dataset with dates fixed at 30 November 2026; `-LNForceLocked YES` shows
what a person who hasn't bought the unlock sees; `-LNShowWelcome YES` shows the welcome; `-LNAppearance` forces light
or dark. Poems typed during the walk carry the run's date, so dates on those cards differ between runs.

## 5. Not walked by the simulator

| What | Where it's checked |
|---|---|
| A real sandbox purchase, restore and what unlocks | Phone check 7 |
| Saving from the share sheet to Photos or Files | Phone check 1 |
| Privacy policy and Help and support pages in Safari | Phone check 9, after the site is live |
| Reduce Motion, Reduce Transparency, Bold Text, Increase Contrast, VoiceOver | Section 6a and phone checks 3 to 5, 8 |
| Restoring a version (needs two versions over five minutes) | Unit tests (`VersionKeeper`), phone check 10 |
| A full phone refusing to write a file | Code review (UX-9, UX-18) |
| Notifications, widgets, Live Activities, Shortcuts | The app has none |

## 6. Machine rule checks

The walk runs Apple's accessibility audit on each main screen and prints every issue, lists every control under 44 by
44 points, scans visible words for the copy rules, and times launch, opening the editor, the Press and Settings, and
search on 310 poems. Results print as `AUDIT|`, `TARGET|`, `COPY|`, `CHECK|` and `TIME|` lines in the job log, with
small copies of every picture as `SHOT` lines.

Known false alarms (check by eye, never ignore): Apple's contrast check samples through the iOS 26 navigation bar
glass; the poem text view reports its gutter as one element; the style strip's thumbnails are pictures of text.

## 6a. Reviewed in the code (Opus, 2026-12-07, main at eea5ed7)

| Area | Found | Result |
|---|---|---|
| Reduce Transparency | No custom glass or blur. Navigation and keyboard bars are the system's, which turn solid on their own | Holds; phone check 5 |
| Reduce Motion | Three animations: keyboard state 0.2 s ease-out, press hint opacity, margin panel default animation. No rises or bounces | Holds; margin panel should use opacity only (UX-20 note) |
| VoiceOver | Card swipe actions are also in the context menu and read as actions; cards read as one; "Lines" rotor reads "Line 3, about 8 syllables"; gutter hidden; style lock labeled "Part of the unlock"; preview labeled | "Version kept" is never announced (UX-6) |
| Dynamic Type | Fixed sizes: navigation bar titles 34 and 17 pt serif (UX-10); welcome title 44 pt (display title, fits at every size, but should scale, UX-10); gutter numbers follow the poem font, capped at 20 pt on purpose so the poem keeps its width; Press card sizes are part of the picture | Two to fix |
| Icons | Every control with an icon also has a word: Notebooks, New poem, Options, versions, Margin. Keyboard bar is all words. The only icon alone is the style-strip lock, labeled | Holds |
| Copy and colors | No exclamation marks, "please", "click", "simply", "just" or "easy" in any string. One accent, used for primary buttons and the press rule. Rhyme colors also carry a letter; sound patterns use underline and shading; added lines in Versions are shaded only, with "Added" for VoiceOver | Holds; shading-only in Versions noted (UX-19) |

## 7. Product design rules checked

| Rule (CLAUDE.md) | Result |
|---|---|
| Line breaks are the writer's; long lines wrap with a hanging indent | Holds in editor and Press (J8 long word, long lines) |
| Poems in the serif, everything else in the sans | Holds, except navigation titles, which are serif by design choice (recorded in the design system) |
| One accent color, never the only signal | Holds |
| Actions are words | Holds |
| No guilt mechanics | Holds: no streaks, counts of days or reminders |
| Text grows to the largest size without clipping; 44 pt targets | See big-text run and TARGET lines |
| Syllable counts labeled as estimates wherever they appear | Fails in the editor gutter and the Options toggle (UX-5) |
| Poems never leave the phone except through share or export the writer starts | Holds; privacy guard green |
| Never charge for writing, editing, versions or export; Plain free | Holds (J9) |

## 8. First use: where a brand-new person gets stuck

In the order a new person meets them.

1. **Welcome:** clear. Four points, one main button and a way to see an example first. No account, no permission
   prompts. Holds.
2. **The first poem:** Start writing lands on a page with the keyboard down and an empty body with no prompt. The title
   field says "Title"; nothing says where the poem goes. Return in the title may not move to the poem (the walk
   checks). UX-1, severity 3.
3. **The numbers in the margin:** two columns of numbers appear with no key. Nothing says the right-hand one is an
   estimated syllable count. UX-5, severity 3.
4. **"Is this saved?":** a new poem shows "0 versions" and no "Saved" for five minutes. UX-4, severity 2.
5. **Finding the tools:** rhymes need a selected word or the keyboard bar; moving a line to the margin, joining lines
   and the breath mark are inside More; forms, scansion and correcting counts are inside Options. Nothing in the app
   explains them, the welcome can't be seen again, and Help and support goes to a site that isn't live yet. UX-2 and
   UX-21, severity 3.
6. **The first Press:** works for a short poem. A free person starts on Plain, sees the other styles with a lock, and
   picking one turns Share into Unlock. Not a dead end. A long poem opens on Story with Share turned off and a notice
   (UX-12, severity 2).
7. **The unlock sheet:** no word to close it; before the purchase exists in App Store Connect it shows "Unlock" with
   no price, then an error line. UX-11, severity 2.
8. **A week later:** nothing changes with time, so nothing to relearn. The "Pressed" filter can count poems that were
   never shared (UX-8).

## 9. Phone checks (Graham, before testers)

Ten minutes with the next test build.

1. Press a poem, Share, Save Image: it lands in Photos at full size; PDF to Files opens with every page.
2. Force-quit while writing a new poem, reopen: the poem and its text are there.
3. VoiceOver on the notebook and the editor: reads in order; a card's Delete and Move are offered as actions; the
   Lines rotor reads each line with its syllable estimate.
4. Reduce Motion on: nothing slides or bounces.
5. Reduce Transparency on: the bars are solid and readable.
6. Largest accessibility text (Settings, Accessibility, Larger Text): Welcome, editor, Press and Settings read without
   broken words; navigation titles grow.
7. Sandbox purchase (after Grok creates the unlock): buy, close and reopen, Restore, see Letterpress and Typewriter
   open.
8. Bold Text and Increase Contrast on: everything readable, the accent still distinct.
9. Privacy policy and Help and support open the live pages (after the site is deployed).
10. Write, wait five minutes, change a line, open Versions, restore the first: your newer text is kept as a version.

## 10. People tests

**First impression (5 seconds), Welcome screen.** Pass sounds like "a place to write poems, private, on my phone".
Fail sounds like "a social app for poetry" or "a reading app".

**Five tasks** (read exactly; name no button):
1. Write a short poem with two stanzas and give it a title.
2. Take one line out of your poem without losing it, then bring it back.
3. Find an earlier draft of your poem.
4. Make a picture of your poem you could post to a Story, with your name on it.
5. Keep your poems about one subject together, separate from the rest.

**SUS and the two open questions** as in the standard. Answers go in Graham's private doc, not this repo.

## 11. Runs

| Date | Commit | Result |
|---|---|---|
| 2026-12-07 | audit/ux-1.0 (run 47843171399) | Code and first-use review: UX-1 to UX-21. Walk: 69 pictures in five configs; stopped at iOS 26's delete popover in every config (test-side, fixed). Found UX-22 to UX-25. Four findings at severity 3 before the walk, five after. |
| 2026-12-07 | main at 7c20c32 (run 47871908613) | Dark all passed; light 51 passed, 7 test-side; big-text found UX-26 (fixed in #11); small-phone cancelled by GitHub. |
| 2026-12-07 | main at e1cde1f (run 3, started) | First walk of Plum ink and Epic 6c. |
| 2026-12-07 | main after #13 (run 47906985199) | Pro: all tests completed, 51 checks passed, failures test-side; small phone 22 passed; big-text simulator timed out. Found UX-30, UX-31. |
| 2026-12-07 | main at ee413ab (run 47927558407) | Pro 48 passed, small phone 22 passed, failures test-side; big-text lost the simulator. UX-26 and UX-28 confirmed in CoreFlow XXXL pictures; UX-29 redone. |
