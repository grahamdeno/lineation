import Foundation
import SwiftData

/// Deleted poems and notebooks wait here for 30 days, with every version, before they're removed for good.
enum Wastebasket {
    static let keepDays = 30

    static func move(_ poem: Poem, now: Date = .now) { poem.deletedAt = now }
    static func move(_ notebook: Notebook, now: Date = .now) { notebook.deletedAt = now }
    static func restore(_ poem: Poem) {
        poem.deletedAt = nil
        // An emptied poem comes back with its last draft, so it isn't swept away again as empty.
        if PoemText.isBlank(poem.title), PoemText.isBlank(poem.body), poem.ghostLines.isEmpty,
           let last = poem.sortedVersions.last(where: { !PoemText.isBlank($0.body) || !PoemText.isBlank($0.title) }) {
            poem.title = last.title
            poem.body = last.body
        }
    }
    static func restore(_ notebook: Notebook) { notebook.deletedAt = nil }

    /// Whole days left before an item is removed for good, never below zero.
    static func daysLeft(deletedAt: Date, now: Date = .now) -> Int {
        let elapsed = now.timeIntervalSince(deletedAt) / 86_400
        return max(0, keepDays - Int(elapsed.rounded(.down)))
    }

    static func isExpired(deletedAt: Date, now: Date = .now) -> Bool {
        now.timeIntervalSince(deletedAt) >= Double(keepDays) * 86_400
    }

    /// Removes for good everything that has waited 30 days. A notebook's poems stay; they only lose the notebook.
    static func purge(in context: ModelContext, now: Date = .now) {
        let poems = (try? context.fetch(FetchDescriptor<Poem>(predicate: #Predicate { $0.deletedAt != nil }))) ?? []
        for p in poems where isExpired(deletedAt: p.deletedAt!, now: now) {
            PressedPages.remove(poemID: p.id)
            Epigraphs.set(nil, for: p.id)
            context.delete(p)
        }
        let notebooks = (try? context.fetch(FetchDescriptor<Notebook>(predicate: #Predicate { $0.deletedAt != nil }))) ?? []
        for nb in notebooks where isExpired(deletedAt: nb.deletedAt!, now: now) {
            for p in nb.poems { p.notebook = nil }
            context.delete(nb)
        }
    }

    /// Empties the Wastebasket now.
    static func emptyNow(in context: ModelContext) {
        purge(in: context, now: .distantFuture)
    }
}
