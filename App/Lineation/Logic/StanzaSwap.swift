import Foundation

/// Stanzas of a poem body (blank lines separate them), and swapping one stanza for another.
enum StanzaSwap {
    static func stanzas(_ body: String) -> [[String]] {
        var out: [[String]] = []
        var current: [String] = []
        for line in body.components(separatedBy: "\n") {
            if PoemText.isBlank(line) {
                if !current.isEmpty { out.append(current); current = [] }
            } else {
                current.append(line)
            }
        }
        if !current.isEmpty { out.append(current) }
        return out
    }

    /// The body with stanza `index` replaced (or added at the end if the poem has fewer stanzas). Everything
    /// outside that stanza, blank lines included, is kept exactly as it was.
    static func replace(in body: String, stanza index: Int, with lines: [String]) -> String {
        var all = body.components(separatedBy: "\n")
        var ranges: [Range<Int>] = []
        var start: Int?
        for (i, line) in all.enumerated() {
            if PoemText.isBlank(line) {
                if let s = start { ranges.append(s..<i); start = nil }
            } else if start == nil {
                start = i
            }
        }
        if let s = start { ranges.append(s..<all.count) }
        if ranges.indices.contains(index) {
            all.replaceSubrange(ranges[index], with: lines)
            return all.joined(separator: "\n")
        }
        // Added at the end; the body itself is left exactly as it was, with only the breaks needed before it.
        if PoemText.isBlank(body) { return lines.joined(separator: "\n") }
        let sep = body.hasSuffix("\n\n") ? "" : (body.hasSuffix("\n") ? "\n" : "\n\n")
        return body + sep + lines.joined(separator: "\n")
    }
}
