import Foundation

/// One line of a poem as shown in the editor and the Press.
struct PoemLine: Equatable {
    /// The line number, counting only lines with words. Nil for a stanza break.
    let number: Int?
    let text: String
    var isStanzaBreak: Bool { number == nil }
}

/// Reading a poem body. Line breaks belong to the writer: nothing here reflows text.
enum PoemText {
    static func isBlank(_ s: String) -> Bool {
        s.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// Splits the body on line breaks. Blank lines become stanza breaks; runs of blank lines count as one.
    /// Blank lines at the start and end are dropped.
    static func lines(_ body: String) -> [PoemLine] {
        let raw = body.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var out: [PoemLine] = []
        var number = 0
        for line in raw {
            if isBlank(line) {
                if let last = out.last, !last.isStanzaBreak {
                    out.append(PoemLine(number: nil, text: ""))
                }
            } else {
                number += 1
                out.append(PoemLine(number: number, text: line))
            }
        }
        while let last = out.last, last.isStanzaBreak { out.removeLast() }
        return out
    }

    static func lineCount(_ body: String) -> Int {
        lines(body).filter { !$0.isStanzaBreak }.count
    }

    static func stanzaCount(_ body: String) -> Int {
        let l = lines(body)
        return l.isEmpty ? 0 : l.filter(\.isStanzaBreak).count + 1
    }

    static func firstLine(_ body: String) -> String? {
        lines(body).first { !$0.isStanzaBreak }?.text.trimmingCharacters(in: .whitespaces)
    }

    /// The text lines in order, with "" for each stanza break, ready for the Press.
    static func pressLines(_ body: String) -> [String] {
        lines(body).map(\.text)
    }
}
