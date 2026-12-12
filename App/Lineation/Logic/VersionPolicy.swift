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

/// A line-by-line comparison of two versions, in reading order: lines kept, added and removed, with removed
/// lines shown where they used to be. "" is a stanza break.
enum LineDiff {
    enum Kind: Equatable { case same, added, removed }
    struct Op: Equatable, Identifiable {
        let kind: Kind
        let text: String
        /// Stable across versions for the same line, so a line that stays put doesn't move or flash.
        let id: String
    }

    static func ops(from oldAll: [String], to newAll: [String]) -> [Op] {
        // The same opening and closing lines are kept as they are, so only the changed middle is compared.
        var head = 0
        while head < oldAll.count, head < newAll.count, oldAll[head] == newAll[head] { head += 1 }
        var tail = 0
        while tail < oldAll.count - head, tail < newAll.count - head,
              oldAll[oldAll.count - 1 - tail] == newAll[newAll.count - 1 - tail] { tail += 1 }
        let old = Array(oldAll[head..<(oldAll.count - tail)])
        let new = Array(newAll[head..<(newAll.count - tail)])
        let n = old.count, m = new.count
        var seen: [String: Int] = [:]
        func id(_ kind: String, _ text: String) -> String {
            let key = (kind == "r" ? "r:" : "k:") + text
            let k = seen[key, default: 0]
            seen[key] = k + 1
            return "\(key)#\(k)"
        }
        var out: [Op] = oldAll.prefix(head).map { Op(kind: .same, text: $0, id: id("s", $0)) }
        // Very long changes are shown as removed then added, rather than compared line by line.
        if n * m > 2_000_000 {
            out += old.map { Op(kind: .removed, text: $0, id: id("r", $0)) }
            out += new.map { Op(kind: .added, text: $0, id: id("a", $0)) }
            out += newAll.suffix(tail).map { Op(kind: .same, text: $0, id: id("s", $0)) }
            return out
        }
        // Longest common subsequence table, from the end.
        var lcs = Array(repeating: Array(repeating: 0, count: m + 1), count: n + 1)
        if n > 0 && m > 0 {
            for i in stride(from: n - 1, through: 0, by: -1) {
                for j in stride(from: m - 1, through: 0, by: -1) {
                    lcs[i][j] = old[i] == new[j] ? lcs[i + 1][j + 1] + 1 : max(lcs[i + 1][j], lcs[i][j + 1])
                }
            }
        }
        var i = 0, j = 0
        while i < n || j < m {
            if i < n, j < m, old[i] == new[j] {
                out.append(Op(kind: .same, text: new[j], id: id("s", new[j]))); i += 1; j += 1
            } else if j < m, i == n || lcs[i][j + 1] >= lcs[i + 1][j] {
                out.append(Op(kind: .added, text: new[j], id: id("a", new[j]))); j += 1
            } else {
                out.append(Op(kind: .removed, text: old[i], id: id("r", old[i]))); i += 1
            }
        }
        out += newAll.suffix(tail).map { Op(kind: .same, text: $0, id: id("s", $0)) }
        return out
    }

    static func lines(_ body: String) -> [String] {
        PoemText.lines(body).map { $0.isStanzaBreak ? "" : $0.text }
    }
}
