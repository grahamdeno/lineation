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
