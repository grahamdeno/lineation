import Foundation

/// Edits on a poem body that keep the writer's line breaks intact.
enum PoemEditing {
    /// The range of the line that holds `location`, without its line break.
    static func lineRange(in body: String, at location: Int) -> NSRange {
        let ns = body as NSString
        let loc = max(0, min(location, ns.length))
        var r = ns.paragraphRange(for: NSRange(location: loc, length: 0))
        let text = ns.substring(with: r)
        if text.hasSuffix("\n") { r.length -= 1 }
        return r
    }

    static func line(in body: String, at location: Int) -> String {
        (body as NSString).substring(with: lineRange(in: body, at: location))
    }

    /// The last word (letters and apostrophes) on the line holding `location`, with its range in the body.
    static func lastWord(in body: String, at location: Int) -> (word: String, range: NSRange)? {
        let r = lineRange(in: body, at: location)
        let ns = body as NSString
        let line = ns.substring(with: r) as NSString
        var end = line.length
        func isWordChar(_ c: unichar) -> Bool {
            guard let scalar = Unicode.Scalar(c) else { return false }
            return CharacterSet.letters.contains(scalar) || c == 0x27 || c == 0x2019
        }
        while end > 0, !isWordChar(line.character(at: end - 1)) { end -= 1 }
        var start = end
        while start > 0, isWordChar(line.character(at: start - 1)) { start -= 1 }
        // Trailing apostrophes aren't part of the word.
        while end > start, [0x27, 0x2019].contains(line.character(at: end - 1)) { end -= 1 }
        guard end > start else { return nil }
        let range = NSRange(location: r.location + start, length: end - start)
        return (ns.substring(with: range), range)
    }

    /// Removes the line at `location` (and its line break) and returns it, or nil if that line is blank.
    static func cutLine(from body: String, at location: Int) -> (body: String, line: String)? {
        let ns = body as NSString
        guard ns.length > 0 else { return nil }
        let loc = max(0, min(location, ns.length))
        var r = ns.paragraphRange(for: NSRange(location: loc, length: 0))
        let line = ns.substring(with: r).trimmingCharacters(in: .newlines)
        guard !PoemText.isBlank(line) else { return nil }
        // The last line has no break after it: take the break before it instead.
        if !ns.substring(with: r).hasSuffix("\n"), r.location > 0 {
            r = NSRange(location: r.location - 1, length: r.length + 1)
        }
        return (ns.replacingCharacters(in: r, with: ""), line)
    }

    /// Joins the line holding `location` with the next line, with one space between. A stanza break in
    /// between is removed too. Returns the new body and where the cursor goes (the join point), or nil on the last line.
    static func joinWithNextLine(_ body: String, at location: Int) -> (body: String, cursor: Int)? {
        let ns = body as NSString
        let line = lineRange(in: body, at: location)
        var end = line.location + line.length
        guard end < ns.length else { return nil }
        // Skip the line break and any blank lines after it.
        var cut = end
        while cut < ns.length {
            let ch = ns.character(at: cut)
            if ch == 10 || ch == 32 || ch == 9 { cut += 1 } else { break }
        }
        guard cut < ns.length else { return nil }
        // Trim trailing spaces on the first line.
        while end > line.location, ns.character(at: end - 1) == 32 { end -= 1 }
        let joined = ns.replacingCharacters(in: NSRange(location: end, length: cut - end), with: " ")
        return (joined, end + 1)
    }

    /// Puts a line back at the end of the poem, on its own line.
    static func putBack(_ line: String, into body: String) -> String {
        if body.isEmpty { return line }
        return body.hasSuffix("\n") ? body + line : body + "\n" + line
    }

    /// Puts a line back just after the line holding `location` (where the writer is working), or at the end
    /// when there is no cursor. Returns the new body and the range of the line that came back.
    static func putBack(_ line: String, into body: String, after location: Int?) -> (body: String, range: NSRange) {
        let ns = body as NSString
        guard let location, ns.length > 0 else {
            let out = putBack(line, into: body)
            let start = (out as NSString).length - (line as NSString).length
            return (out, NSRange(location: start, length: (line as NSString).length))
        }
        let r = lineRange(in: body, at: location)
        let end = r.location + r.length
        // On the empty last line after a line break, the line goes right there. A blank line between stanzas
        // stays a stanza break: the line goes after it.
        if r.length == 0 && end == ns.length {
            let out = ns.replacingCharacters(in: NSRange(location: end, length: 0), with: line)
            return (out, NSRange(location: end, length: (line as NSString).length))
        }
        let out = ns.replacingCharacters(in: NSRange(location: end, length: 0), with: "\n" + line)
        return (out, NSRange(location: end + 1, length: (line as NSString).length))
    }

    /// Swaps the line holding `location` with the line above (`by: -1`) or below (`by: 1`).
    /// Returns the new body and where the cursor goes, or nil at the top or bottom.
    static func moveLine(_ body: String, at location: Int, by step: Int) -> (body: String, cursor: Int)? {
        let ns = body as NSString
        guard ns.length > 0 else { return nil }
        let here = lineRange(in: body, at: location)
        let offsetInLine = max(0, min(location - here.location, here.length))
        if step < 0 {
            guard here.location > 0 else { return nil }
            let above = lineRange(in: body, at: here.location - 1)
            let a = ns.substring(with: above), b = ns.substring(with: here)
            let span = NSRange(location: above.location, length: here.location + here.length - above.location)
            let out = ns.replacingCharacters(in: span, with: b + "\n" + a)
            return (out, above.location + offsetInLine)
        } else {
            let end = here.location + here.length
            guard end < ns.length else { return nil }
            let below = lineRange(in: body, at: end + 1)
            let a = ns.substring(with: here), b = ns.substring(with: below)
            let span = NSRange(location: here.location, length: below.location + below.length - here.location)
            let out = ns.replacingCharacters(in: span, with: b + "\n" + a)
            return (out, here.location + (b as NSString).length + 1 + offsetInLine)
        }
    }

    /// The whole lines touched by a selection, keeping stanza breaks between them.
    static func selectedLines(in body: String, range: NSRange) -> [String] {
        let ns = body as NSString
        guard range.length > 0, range.location < ns.length else { return [] }
        let clipped = NSRange(location: range.location, length: min(range.length, ns.length - range.location))
        let whole = ns.substring(with: ns.paragraphRange(for: clipped))
        return PoemText.pressLines(whole)
    }

    /// Moves one line (by its position among all lines, blank ones included) to another position.
    /// Returns the new body and where the moved line now starts, or nil if nothing would change.
    static func moveLine(_ body: String, from: Int, to: Int) -> (body: String, location: Int)? {
        var lines = body.components(separatedBy: "\n")
        guard lines.indices.contains(from) else { return nil }
        let target = max(0, min(to, lines.count - 1))
        guard target != from else { return nil }
        let line = lines.remove(at: from)
        lines.insert(line, at: target)
        let location = lines.prefix(target).reduce(0) { $0 + ($1 as NSString).length + 1 }
        return (lines.joined(separator: "\n"), location)
    }

    /// The position (among all lines, blank ones included) of the line holding `location`.
    static func lineIndex(in body: String, at location: Int) -> Int {
        let ns = body as NSString
        let loc = max(0, min(location, ns.length))
        return ns.substring(to: loc).components(separatedBy: "\n").count - 1
    }
}
