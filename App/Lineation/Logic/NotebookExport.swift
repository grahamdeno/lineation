import Foundation

/// Plain-text export of the whole notebook. Always free.
enum NotebookExport {
    struct Entry {
        var title: String
        var body: String
        var firstWritten: Date
        var notebook: String? = nil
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
            parts.append("")
        }
        return parts.joined(separator: "\n")
    }

    /// Writes data to a file in this app's temporary folder, for the share sheet.
    static func temporaryFile(named name: String, data: Data) throws -> URL {
        let safe = name.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("Share", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(safe)
        try data.write(to: url, options: .atomic)
        return url
    }
}
