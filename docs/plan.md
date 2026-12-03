# Lineation: product plan

## Start here

- **What it is:** an iPhone notebook for writing poems that keeps your line breaks, keeps every version, and presses
  a finished poem into a page worth sharing.
- **Where things stand:** 1.0 built under a playbook exception (2026-11-30); first TestFlight build waits on Grok's
  App Store Connect setup. See docs/roadmap.md.
- **Claude project:** "App | Poem". Chats: Poem Product, Poem Build, Poem Review, Poem Grok.
- **Read next:** Decision log, then Next steps. The full backlog is in docs/roadmap.md.

## Concept

- **Problem:** poems get drafted in general notes apps with no versions and no sense of craft. When shared, they look
  like plain screenshots or get forced into quote-maker templates that break the lines.
- **Who:** Graham first, then anyone who writes poems seriously but privately.
- **Today they:** use a notes app plus Instagram, or a poetry community app.
- **What exists:**
  - Community apps (Allpoetry, Poetizer, PoemBrew, VerseLab): an audience, but busy feeds, paid posting and
    plagiarism complaints.
  - Curated reading (Poesie): reading, not writing.
  - Quote makers (Typic, Text2Pic): pretty images that don't know what a line or stanza is.
  - Syllable notepads (Lyrcs, iRhymePad, Lazyjot, Rhymestash, PortaPoet): live counts, mostly for lyricists.
- **This app's difference:** the Press. It typesets a poem with its line breaks intact and carries the writer's name
  and first-written date. The editor alone is not the difference.
- **Core loop:**
  1. Write a poem in the editor.
  2. Revise; versions save on their own, and the writer can keep a version on purpose.
  3. Press the poem (or one stanza) into a Story, square or PDF page.
  4. Share it through the share sheet.

## User journey

**First run:** a welcome page says what Lineation is in four short points (line breaks stay yours, every draft is
kept, press a poem into a page, it stays on this iPhone). Two ways in: "Start writing" opens a new poem straight
away; "See an example poem first" opens a finished example the writer can press immediately.

**Writing:** the editor is a calm page: title, a quiet status line (lines, stanzas, saved), and the poem with line
numbers and estimated syllable counts in the margins. Above the keyboard: Stanza break, Line to margin, Done. With the
keyboard down: Versions, the Margin (when it holds lines) and Options (display toggles, syllable corrections, keep
this version).

**First Press:** once a poem has two lines and hasn't been pressed, one quiet suggestion offers the Press; it goes
away for good when used or dismissed. The Press opens on a large preview of the real card, the format right under it,
the three styles shown as small copies of the card, and the writer's name asked for right where it appears.

**Coming back:** the Notebook shows poems as paper cards grouped by month, with search and Drafts and Pressed
filters. New poem floats at the bottom within thumb reach. Empty poems are tidied away. Nothing nags about time away.

## 1.0 scope

| In 1.0 | Why |
|---|---|
| Notebook with All, Drafts and Pressed filters | Home for every poem |
| Editor: line numbers, stanza breaks, hanging indents, per-line syllable counts labeled as estimates, per-word correction if cheap | The craft-respecting writing space |
| Ghost lines: cut lines move to a side margin and can be dragged back | Cheap, on the phone, makes revision safer |
| Versions: automatic plus "Keep this version", shown as a timeline the writer can scrub, with restore | Revision history without fear of losing a draft |
| Press: Letterpress, Night and Plain styles; Story, Square and PDF page formats; name, first-written date and credit-line toggles; share sheet only | The differentiator |
| Press a selected line or stanza as its own card | Small, strengthens sharing |
| Export the whole notebook as plain text | Writers can always get their poems back |
| One-time unlock for Letterpress, Night and higher-resolution output | Pays for the app without charging for writing |

| Out of 1.0 | Why |
|---|---|
| Rhyme letters, sound mode, stress marks, form templates, line re-breaking by gesture, word strip, breath marks, custom fonts and themes | Release 1.1, craft tools |
| Constraint dice, cut-up, erasure, found poetry, commonplace book, form suggestions, yearly chapbook | Release 1.2, practice and play |
| Read-aloud check, audio pinned to words, line-by-line reading | Release 1.3; needs microphone and speech permissions |
| Circles, margin notes, letters, collaborative poems, links back to full poems | Release 2.0; needs a server or iCloud sharing, a security review and moderation |
| Shared daily prompt feed, slow feed, print ordering | Held for separate decisions |
| Accounts, server, AI, non-English syllable counts, iCloud sync, iPad, collections, widgets, Watch | Keeps 1.0 small and private |

## Platform check

- **Apple features:** on-device storage (SwiftData), image rendering for cards, PDF rendering, the share sheet,
  StoreKit for the one-time unlock. iPhone only.
- **Permissions:** none in 1.0. The share sheet saves images to Photos without the app asking for Photos access.
- **Leaves the phone:** nothing, except what the writer shares or exports. **Running costs:** $0 at 10, 1,000 and
  10,000 users.
- **Review risks:**
  - 4.3, crowded category: medium. Cleared by the Press and the editor's craft features, shown in screenshots.
  - 4.2, minimum functionality: low.
  - 5.1.1, privacy: App Privacy answer is Data Not Collected.
  - 1.2, user-generated content: does not apply with no community.
- **Open technical question:** how accurate on-device syllable counting can be (a bundled pronouncing dictionary plus
  fallback rules). Sonnet runs a small test before the editor is built.
- **Fonts:** Newsreader and Inter, both under the Open Font License, bundled.

## Copy deck

Draft strings from the approved mockup. Final wording is approved in Shape.

- **App Store name:** Lineation. **Subtitle (proposed, 25 characters):** Poetry notebook and press.
- **Notebook:** title "Notebook"; button "New poem"; filters "All", "Drafts", "Pressed"; footer "Stored on this
  iPhone only".
- **Editor:** toggles "Syllables on", "Line numbers on"; link "[n] versions"; divider label "Stanza"; status "Saved ·
  version [n]"; button "Save as new version"; note "Long lines wrap with a hanging indent, so your line breaks stay
  yours on any screen."
- **Versions:** title "Versions"; subtitle "First written [date]"; buttons "Compare two", "Restore a version".
- **Press:** title "Press"; section labels "Style", "Format"; styles "Letterpress", "Night", "Plain"; formats
  "Story", "Square", "PDF page"; toggles "Show my name", "Show first-written date"; button "Share".
- **Card footer:** "[Writer's name]" over "First written [date]". Credit line (free output, on by default): "Pressed
  with Lineation".

## Approved defaults

| Setting | Default | Why |
|---|---|---|
| Syllable counts | On | Approved with the mockup, 2026-11-21 |
| Line numbers | On | Approved with the mockup, 2026-11-21 |
| Card shows name and first-written date | On | Approved with the mockup; supports attribution |
| Credit line on free Press output | On, anyone can turn it off at no cost | Helps people find the app without charging to remove a mark |

## Decision log

Newest first. Refined decisions only.

| Date | Decision | Why |
|---|---|---|
| 2026-12-03 | 1.0 scope frozen as built plus Fable's pre-release fixes; a severity 3 or 4 failure that can't be fixed in one round moves to 1.1 (word strip first, then form guides) | Fable's review; release needs a fixed target |
| 2026-12-03 | Unlock confirmed: $5.99 one-time, Family Sharing, Product ID com.grahamdeno.lineation.unlock; covers Letterpress, Night, Sea, Blush, Typewriter, Sans and 1080 by 1920 images | Graham approved |
| 2026-12-03 | Release builds never unlock automatically; only Debug builds do | App Review and TestFlight share Apple's sandbox (Fable finding 1) |
| 2026-12-03 | Example poem is marked and its cards carry no name or date; keyboard "Words" renamed "Rhymes" | Graham approved |
| 2026-12-03 | Notebooks added to 1.0: create, rename, delete, switch, move poems; deleting a notebook keeps its poems | Graham asked to keep separate notebooks; adding stored data before release avoids a later migration |
| 2026-12-03 | 1.1 craft tools built with 1.0: rhyme letters, scansion, sound patterns, form guides, breath marks, word strip, join lines, Press typefaces and themes | Graham asked to finish 1.0 and 1.1 together |
| 2026-12-03 | Newsreader bundled for poems and cards; the interface keeps the system font instead of Inter | System font scales perfectly with Dynamic Type and saves about 1 MB |
| 2026-12-03 | CMU Pronouncing Dictionary bundled for syllables, stress and rhyme, with acknowledgements in Settings | Better counts than spelling rules; BSD license; stays on the phone |
| 2026-12-03 | Word strip offers rhymes, near rhymes and sound-alikes, not synonyms; line re-breaking is "Join with next line" plus Return, not a pinch gesture | No thesaurus data that fits on the phone; a gesture without a word alternative breaks the design rules |
| 2026-12-02 | Design and journey pass: welcome with an example poem, paper-card Notebook with search, calm editor with a keyboard bar, Press as a showcase, fuller cards set at the visual center | Graham asked for a senior design pass; the first build had no journey |
| 2026-12-02 | Contrast fix: filled buttons use a deeper red with white text in dark mode | White on light coral measured about 3:1 |
| 2026-11-30 | Playbook exception: build 1.0 and put it on Graham's phone without the usual gates | Graham's call |
| 2026-11-30 | Repo created: public grahamdeno/lineation, README and Swift .gitignore, no license | iPhone app with no server and no data about real people; free Actions minutes; all rights reserved |
| 2026-11-30 | Name: Lineation | No App Store clash; one pending, unrelated 042 filing; the craft term for line breaks |
| 2026-11-30 | Release roadmap approved, with ghost lines, the versions timeline and stanza cards added to 1.0 | Cheap, on the phone, strengthen the core loop |
| 2026-11-30 | Pricing lean: free core; one-time $5.99 unlock for Letterpress, Night and higher resolution; no subscription or timed trial; Family Sharing on. Price confirmed again at Stage 3 | Never charge for writing or getting work back; Poetizer's paid posting drew backlash |
| 2026-11-30 | Notebook export in 1.0 is plain text | The Press already makes a PDF of any single poem |
| 2026-11-30 | Credit line on free output, on by default, free to turn off | Discovery without a paywalled watermark |
| 2026-11-21 | Go, on the condition that 1.0 stays small and frozen | Fable's Stage 0 review |
| 2026-11-21 | Mockup approved: Notebook, Writing, Versions, Press, Pressed card ([canvas](https://claude.ai/artifact/QVSRpxoFRRbj9cu8xLwKEp)) | The shape of 1.0 |
| 2026-11-21 | Concept: Notebook and Press, private-first. Circles held for 2.0; open community ruled out | The open gap that is affordable; community brings moderation cost and theft complaints |

## Top risks

1. **Getting found:** small audience, crowded search terms. Mitigations: the credit line, a clear subtitle, a success
   measure set before launch.
2. **The Press must clearly beat a screenshot.** Mitigation: a Press stress test with hard poems (long lines, deep
   indents, many stanzas) on the design canvas before building.
3. **Losing poems and wrong syllable counts.** Mitigations: text export, the iPhone backup, counts labeled as
   estimates.

## Next steps

- [ ] Graham approves this docs PR (merge go).
- [ ] Graham approves a success measure. Proposed: Graham writes and presses at least 10 poems on his own phone in the
      first 30 days of TestFlight use; 90 days after launch, at least 2% of downloads buy the unlock and no review
      reports a lost poem (Opus proposes, Graham decides).
- [ ] Press stress test on the design canvas with hard poems (Opus).
- [ ] Shape the first 1.0 items as stories with acceptance criteria (Opus).
- [ ] Syllable-count accuracy test (Sonnet, after the first handoff).
- [ ] Grok creates the App Store Connect record and bundle ID from names Graham approves (Grok, later).
