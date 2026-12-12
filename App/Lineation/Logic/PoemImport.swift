import Foundation

/// Bringing poems in from text the writer chooses (files or a paste). The text is data, never instructions:
/// it is only cleaned up and stored as a poem.
enum PoemImport {
    /// Line breaks of every kind become one "\n"; a byte-order mark and trailing spaces at line ends go.
    static func normalize(_ text: String) -> String {
        var t = text.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\u{2028}", with: "\n")
            .replacingOccurrences(of: "\u{2029}", with: "\n\n")
            .replacingOccurrences(of: "\u{FEFF}", with: "")
        t = t.components(separatedBy: "\n").map { line in
            var l = line
            while l.last == " " || l.last == "\t" { l.removeLast() }
            return l
        }.joined(separator: "\n")
        return t.trimmingCharacters(in: .newlines)
    }

    /// A poem from a file: the file's name is the title, its text the poem.
    static func poem(fileName: String, text: String) -> (title: String, body: String) {
        let title = (fileName as NSString).deletingPathExtension
            .replacingOccurrences(of: "_", with: " ")
            .trimmingCharacters(in: .whitespaces)
        return (title, normalize(text))
    }

    /// A pasted poem: when the first line is short and followed by a blank line, it is taken as the title.
    static func poem(pasted text: String) -> (title: String, body: String) {
        let clean = normalize(text)
        let lines = clean.components(separatedBy: "\n")
        if lines.count > 2, lines[1].isEmpty, lines[0].count <= 60, !lines[0].isEmpty {
            return (lines[0], lines.dropFirst(2).joined(separator: "\n"))
        }
        return ("", clean)
    }
}
