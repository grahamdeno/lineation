import Foundation

/// Estimated syllable counts: the bundled pronouncing dictionary first, then spelling rules.
/// Always shown as estimates; the writer can correct any word.
enum Syllables {
    /// Common words the rules below get wrong.
    static let exceptions: [String: Int] = [
        "poem": 2, "poems": 2, "poet": 2, "poets": 2, "poetry": 3, "poetic": 3,
        "lineation": 4, "every": 2, "everything": 3, "idea": 3, "ideas": 3,
        "quiet": 2, "being": 2, "going": 2, "doing": 2, "seeing": 2,
        "create": 2, "created": 3, "toward": 1, "towards": 1,
        "fire": 1, "hour": 1, "hours": 1, "our": 1, "family": 3,
        "people": 2, "real": 1, "area": 3, "lion": 2, "violet": 3,
        "science": 2, "piano": 3, "naive": 2, "cruel": 2, "ruin": 2,
        "rhythm": 2, "rhythms": 2, "prism": 2, "chasm": 2,
    ]

    private static let silentLE = try! NSRegularExpression(pattern: "([aeiou]l)e$")
    private static let spokenES = try! NSRegularExpression(pattern: "(?:[sxzcg]|ch|sh)es$")
    private static let ending = try! NSRegularExpression(pattern: "(?:[^laeiouy]es|ed|[^laeiouy]e)$")
    private static let leadingY = try! NSRegularExpression(pattern: "^y")
    private static let vowelGroup = try! NSRegularExpression(pattern: "[aeiouy]{1,2}")

    /// Lowercased letters only. Apostrophes are dropped so "don't" counts as "dont".
    static func normalize(_ word: String) -> String {
        String(word.lowercased().unicodeScalars.filter { CharacterSet.letters.contains($0) }.map(Character.init))
    }

    /// The words in a line, in order, as typed (punctuation trimmed).
    static func words(in line: String) -> [String] {
        line.split(whereSeparator: { $0.isWhitespace || $0 == "-" || $0 == "\u{2014}" || $0 == "\u{2013}" || $0 == "/" })
            .map { String($0).trimmingCharacters(in: CharacterSet.letters.inverted) }
            .filter { !normalize($0).isEmpty }
    }

    /// Estimated syllables in one word. A correction the writer saved wins.
    static func count(word: String, overrides: [String: Int] = [:]) -> Int {
        let w = normalize(word)
        if w.isEmpty { return 0 }
        if let fixed = overrides[w] { return fixed }
        if let known = exceptions[w] { return known }
        if let fromDictionary = Pronouncer.shared.syllables(word), fromDictionary > 0 { return fromDictionary }
        return estimate(w)
    }

    /// Spelling rules for words the dictionary doesn't know.
    static func estimate(_ w: String) -> Int {
        if w.count <= 3 { return 1 }
        // "whole", "smile": a silent e after a vowel and l.
        var stripped = silentLE.stringByReplacingMatches(in: w, range: NSRange(location: 0, length: (w as NSString).length), withTemplate: "$1")
        stripped = ending.stringByReplacingMatches(in: stripped, range: NSRange(location: 0, length: (stripped as NSString).length), withTemplate: "")
        stripped = leadingY.stringByReplacingMatches(in: stripped, range: NSRange(location: 0, length: (stripped as NSString).length), withTemplate: "")
        var n = vowelGroup.numberOfMatches(in: stripped, range: NSRange(location: 0, length: (stripped as NSString).length))
        // "wanted", "faded": the -ed is spoken after t or d.
        if w.hasSuffix("ted") || w.hasSuffix("ded") { n += 1 }
        // "boxes", "wishes", "faces": the -es is spoken after these sounds.
        if spokenES.firstMatch(in: w, range: NSRange(location: 0, length: (w as NSString).length)) != nil { n += 1 }
        return max(1, n)
    }

    /// True when the line has Latin-script letters to count. Japanese, Arabic and other scripts get no estimate.
    static func canCount(_ line: String) -> Bool {
        line.unicodeScalars.contains { $0.isASCII && CharacterSet.letters.contains($0) }
    }

    static func count(line: String, overrides: [String: Int] = [:]) -> Int {
        words(in: line).reduce(0) { $0 + count(word: $1, overrides: overrides) }
    }
}
