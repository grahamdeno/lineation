import Foundation

/// Plain-text export of the whole notebook. Always free.
enum NotebookExport {
    struct Entry {
        var title: String
        var body: String
        var firstWritten: Date
        var notebook: String? = nil
        /// Lines set aside in the Margin: the writer's words too, so they go out with the poem.
        var margin: [String] = []
    }

    /// The Margin, as a short block under a poem.
    static func marginBlock(_ lines: [String]) -> [String] {
        let kept = lines.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard !kept.isEmpty else { return [] }
        return ["", "In the margin:"] + kept
    }

    static func text(_ entries: [Entry], exportedAt: Date = .now, calendar: Calendar = .current) -> String {
        let fmt = DateFormatter()
        fmt.calendar = calendar
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyy-MM-dd"
        var parts: [String] = ["Lineation notebook, exported \(fmt.string(from: exportedAt))", ""]
        let sorted = entries.sorted {
            let a = $0.notebook ?? "", b = $1.notebook ?? ""
            return a == b ? $0.firstWritten < $1.firstWritten : a < b
        }
        var currentNotebook: String?? = .none
        for e in sorted {
            if currentNotebook != .some(e.notebook) {
                currentNotebook = .some(e.notebook)
                parts.append("=== \(e.notebook ?? "Not in a notebook") ===")
                parts.append("")
            }
            let t = e.title.trimmingCharacters(in: .whitespacesAndNewlines)
            parts.append("* * *")
            parts.append("")
            parts.append(t.isEmpty ? "Untitled" : t)
            parts.append("First written \(fmt.string(from: e.firstWritten))")
            parts.append("")
            let lines = PoemText.pressLines(e.body)
            parts.append(contentsOf: lines)
            parts.append(contentsOf: marginBlock(e.margin))
            parts.append("")
        }
        return parts.joined(separator: "\n")
    }

    /// One poem as its own text file: the poem as it is now, then every earlier version, newest first,
    /// so nothing a writer wrote is left behind.
    static func poemFile(title: String, body: String, firstWritten: Date,
                         versions: [(savedAt: Date, title: String, body: String)], margin: [String] = []) -> String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyy-MM-dd HH:mm"
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        var parts = [t.isEmpty ? "Untitled" : t, "First written \(fmt.string(from: firstWritten).prefix(10))", ""]
        parts.append(contentsOf: PoemText.pressLines(body))
        parts.append(contentsOf: marginBlock(margin))
        let earlier = versions.filter { $0.body != body || $0.title != title }.sorted { $0.savedAt > $1.savedAt }
        if !earlier.isEmpty {
            parts.append(contentsOf: ["", "", "--- Earlier versions ---"])
            for v in earlier {
                parts.append(contentsOf: ["", "Saved \(fmt.string(from: v.savedAt))"])
                let vt = v.title.trimmingCharacters(in: .whitespacesAndNewlines)
                if !vt.isEmpty && vt != t { parts.append(vt) }
                parts.append("")
                parts.append(contentsOf: PoemText.pressLines(v.body))
            }
        }
        return parts.joined(separator: "\n") + "\n"
    }

    /// A file name for a poem: its title, or "Untitled", made unique within one export.
    static func fileName(for title: String, taken: inout Set<String>) -> String {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        // Clean the name first, then make it unique, so two titles can never end up as the same file.
        var clean = (t.isEmpty ? "Untitled" : t)
            .replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        while clean.hasPrefix(".") { clean.removeFirst() }
        if clean.isEmpty { clean = "Untitled" }
        var base = String(clean.prefix(60))
        while base.utf8.count > 200 { base.removeLast() }
        var name = base, n = 2
        while taken.contains(name.lowercased()) { name = "\(base) \(n)"; n += 1 }
        taken.insert(name.lowercased())
        return name + ".txt"
    }

    /// Writes data to a file in this app's temporary folder, for the share sheet.
    static func temporaryFile(named name: String, data: Data) throws -> URL {
        let safe = name.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("Share", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(safe)
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    /// Removes every file made for sharing. Called at launch and when a share sheet closes, so no copy of a
    /// poem lingers after it's shared, deleted or emptied from the Wastebasket.
    static func clearShared() {
        try? FileManager.default.removeItem(at: FileManager.default.temporaryDirectory.appendingPathComponent("Share", isDirectory: true))
    }
}
