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

    /// The whole lines touched by a selection, keeping stanza breaks between them.
    static func selectedLines(in body: String, range: NSRange) -> [String] {
        let ns = body as NSString
        guard range.length > 0, range.location < ns.length else { return [] }
        let clipped = NSRange(location: range.location, length: min(range.length, ns.length - range.location))
        let whole = ns.substring(with: ns.paragraphRange(for: clipped))
        return PoemText.pressLines(whole)
    }
}
