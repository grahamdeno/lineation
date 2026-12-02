import Foundation
import SwiftData

/// Saves versions of a poem as the writer works.
@MainActor
enum VersionKeeper {
    /// Saves a version when the poem changed since the last one. `force` skips the time limit.
    @discardableResult
    static func save(_ poem: Poem, in context: ModelContext, force: Bool, kept: Bool = false, now: Date = .now) -> PoemVersion? {
        let last = poem.latestVersion
        guard VersionPolicy.shouldSave(title: poem.title, body: poem.body,
                                       lastTitle: last?.title, lastBody: last?.body, lastSavedAt: last?.savedAt,
                                       now: now, force: force, startedAt: poem.firstWritten) else {
            if kept, let last, last.body == poem.body, last.title == poem.title { last.kept = true }
            return nil
        }
        let v = PoemVersion(title: poem.title, body: poem.body, savedAt: now, kept: kept)
        context.insert(v)
        poem.versions.append(v)
        return v
    }

    /// Restores an earlier version. The current text is saved first, so nothing is lost.
    static func restore(_ version: PoemVersion, into poem: Poem, in context: ModelContext, now: Date = .now) {
        save(poem, in: context, force: true, now: now)
        poem.title = version.title
        poem.body = version.body
        poem.updatedAt = now
        save(poem, in: context, force: true, now: now.addingTimeInterval(1))
    }
}
