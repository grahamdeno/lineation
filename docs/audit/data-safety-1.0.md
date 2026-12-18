# Lineation 1.0: data-safety and purchase review

Reviewer: Opus, 2026-12-17, on branch release-prep (from main at 6d98ccd, build 1021 code). Requested by the
go-live review (Fable, 2026-12-17, blocker 4) and by roadmap epic 6c ("Opus reviews the deletedAt migration before a
build reaches anyone else"). Opus also wrote some of the 6g to 6j code, so Fable's security review (pending) is the
independent check on this one. Graham approves the result.

**Approved by Graham on 2026-12-17**, for build 1024 (227c0d8), after Fable's security review and re-checks.

## Stored data

| Area | Finding | Result |
|---|---|---|
| Model shape | `Poem`, `PoemVersion`, `Notebook` (App/Lineation/Model/Poem.swift). Every field added after the first TestFlight build (`deletedAt`, `coverName`, `blurb`, `isExample`, `form`) has a default or is optional. | Lightweight migration: older test builds open unchanged. Pass. |
| Versions | `versions` cascade-delete with their poem. Only a poem removed for good takes its versions. | Pass. |
| Notebook delete | `.nullify`: a deleted notebook's poems stay in All poems. | Pass. |
| Wastebasket | `deletedAt` set on delete; purge after 30 days on launch; Empty now asks first. A device clock set far ahead would purge early (accepted: the same is true of Photos' Recently Deleted). | Pass. |
| Emptied poem | Found: leaving a poem whose title, body and margin were cleared deleted it outright with every version. Fixed in 5e244b0: if it has versions it goes to the Wastebasket with Undo; only a never-written poem is discarded. | Fixed. |
| Export | Found: margin lines were not exported. Fixed in 5e244b0, with ExportMarginTests. Export of each poem includes every earlier version. | Fixed. |
| Store failure | Found: the app called `fatalError` if the store couldn't open (a crash loop with no way out). Fixed in 5e244b0: a calm page says the poems are still there and links to support. The store file is never touched or replaced. | Fixed. |
| Versioned schema | No `VersionedSchema` yet. Lightweight migrations work without one, and a V1 schema matching this exact model can be adopted in 1.1 when the first change needs a custom stage. | Accepted for 1.0; decision recorded. |
| Other on-device data | UserDefaults: settings, epigraphs, resting dates, pressed-page records; pressed thumbnails in Application Support/Pressed (complete file protection); share files in tmp/Share, written with complete protection and cleared at launch and when the share sheet closes. All local, covered by the privacy manifest (CA92.1). | Pass. |

## Purchase

| Area | Finding | Result |
|---|---|---|
| Product | `com.grahamdeno.lineation.unlock`, non-consumable, $5.99, Family Sharing (approved 2026-12-03). Price shown from `displayPrice`, never hard-coded. | Pass in code. Existence in App Store Connect to be confirmed by Grok. |
| Entitlement | `Transaction.currentEntitlements`, verified only, revocation honored; `Transaction.updates` listened to for the app's life. | Pass. |
| Release builds | Release builds (TestFlight, App Review, App Store) never unlock for free (`detectTestBuild` is DEBUG only). | Pass. |
| Restore | In Settings (Papers and typefaces) and on the unlock sheet; `AppStore.sync()`. | Pass. |
| Product not loaded | Found: if the product failed to load at launch, Buy said the App Store couldn't be reached until the next launch. Fixed in f254f7a: Buy asks again first. | Fixed. |
| Ask to Buy | Found: a pending purchase showed nothing. Fixed in f254f7a: "Waiting for approval." | Fixed. |
| Free promises | Writing, versions, export, full resolution, PDF, Text, Plum and Plain need no purchase (checked in PressView and SettingsView). | Pass. |

## Still to do before Submit for Review

- Fable: security review (go-live requirement) and the second pass on the live journey run.
- Grok: confirm the unlock exists, is Ready to Submit, attached to version 1.0, and that the Paid Apps agreement is active; one sandbox buy and restore on a TestFlight build, recorded here.
- Graham: approve this review.
