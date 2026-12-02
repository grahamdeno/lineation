import Foundation

/// When a version is saved, and how two versions differ.
enum VersionPolicy {
    /// Versions save on their own at most this often while the writer keeps typing.
    static let minimumInterval: TimeInterval = 5 * 60

    /// True when the poem differs from the last saved version and either the save is forced
    /// (leaving the poem, keeping on purpose) or enough time has passed since the last version.
    static func shouldSave(title: String, body: String,
                           lastTitle: String?, lastBody: String?, lastSavedAt: Date?,
                           now: Date, force: Bool, startedAt: Date? = nil) -> Bool {
        let empty = PoemText.isBlank(body) && PoemText.isBlank(title)
        if lastBody == nil {
            // The first version waits for a real draft: leaving the poem, keeping on purpose,
            // or five minutes of writing. Not the first keystroke.
            guard !empty else { return false }
            if force { return true }
            guard let startedAt else { return true }
            return now.timeIntervalSince(startedAt) >= minimumInterval
        }
        let changed = title != (lastTitle ?? "") || body != (lastBody ?? "")
        guard changed else { return false }
        if force { return true }
        guard let lastSavedAt else { return true }
        return now.timeIntervalSince(lastSavedAt) >= minimumInterval
    }

    struct Change: Equatable {
        var added: [String]
        var removed: [String]
    }

    /// Lines in `new` that aren't in `old` and the reverse, counting repeats. Stanza breaks are ignored.
    static func change(from old: String?, to new: String) -> Change {
        let oldLines = old.map { PoemText.lines($0).filter { !$0.isStanzaBreak }.map(\.text) } ?? []
        let newLines = PoemText.lines(new).filter { !$0.isStanzaBreak }.map(\.text)
        var remaining = oldLines
        var added: [String] = []
        for line in newLines {
            if let i = remaining.firstIndex(of: line) { remaining.remove(at: i) } else { added.append(line) }
        }
        return Change(added: added, removed: remaining)
    }

    /// One plain line describing a version against the one before it.
    static func summary(from old: String?, oldTitle: String? = nil, to new: String, newTitle: String? = nil) -> String {
        guard let old else {
            let n = PoemText.lineCount(new)
            return "First draft, \(n) \(n == 1 ? "line" : "lines")"
        }
        let c = change(from: old, to: new)
        let changed = max(c.added.count, c.removed.count)
        if changed == 0 {
            if PoemText.stanzaCount(old) != PoemText.stanzaCount(new) { return "Stanzas rearranged" }
            if let oldTitle, let newTitle, oldTitle != newTitle { return "Title changed" }
            return "No line changes"
        }
        if c.removed.isEmpty { return "\(c.added.count) \(c.added.count == 1 ? "line" : "lines") added" }
        if c.added.isEmpty { return "\(c.removed.count) \(c.removed.count == 1 ? "line" : "lines") removed" }
        return "\(changed) \(changed == 1 ? "line" : "lines") changed"
    }
}
