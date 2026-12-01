import Foundation

/// Plain-text export of the whole notebook. Always free.
enum NotebookExport {
    struct Entry {
        var title: String
        var body: String
        var firstWritten: Date
    }

    static func text(_ entries: [Entry], exportedAt: Date = .now, calendar: Calendar = .current) -> String {
        let fmt = DateFormatter()
        fmt.calendar = calendar
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyy-MM-dd"
        var parts: [String] = ["Lineation notebook, exported \(fmt.string(from: exportedAt))", ""]
        for e in entries.sorted(by: { $0.firstWritten < $1.firstWritten }) {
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
