import Foundation

// MARK: - Rhyme scheme

/// Rhyme letters for each line (ABAB...). Lines whose last words rhyme share a letter.
enum RhymeScheme {
    struct Result: Equatable {
        /// One entry per numbered line, in order.
        var letters: [String]
        /// Letters used by more than one line: these lines actually rhyme.
        var shared: Set<String>
    }

    static func lastWord(_ line: String) -> String? {
        Syllables.words(in: line.replacingOccurrences(of: Breath.mark, with: " ")).last
    }

    /// The rhyme sound of a word: from the dictionary, or its last three letters if it's unknown.
    static func key(_ word: String, pronouncer: Pronouncer = .shared) -> String {
        if let k = pronouncer.rhymeKey(word) { return k }
        let w = Syllables.normalize(word)
        return "~" + String(w.suffix(3))
    }

    static func letters(for lines: [String], pronouncer: Pronouncer = .shared) -> Result {
        var keyToLetter: [String: String] = [:]
        var counts: [String: Int] = [:]
        var out: [String] = []
        var next = 0
        for line in lines {
            guard let word = lastWord(line) else { out.append(""); continue }
            let k = key(word, pronouncer: pronouncer)
            let letter: String
            if let l = keyToLetter[k] {
                letter = l
            } else {
                letter = label(next)
                next += 1
                keyToLetter[k] = letter
            }
            counts[letter, default: 0] += 1
            out.append(letter)
        }
        return Result(letters: out, shared: Set(counts.filter { $0.value > 1 }.map(\.key)))
    }

    /// A, B, ... Z, then AA, BB ...
    static func label(_ i: Int) -> String {
        let base = Character(UnicodeScalar(65 + i % 26)!)
        return String(repeating: String(base), count: i / 26 + 1)
    }
}

// MARK: - Breath marks

enum Breath {
    /// A caesura mark the poet places where a reader should pause. Shown faintly and carried onto pressed cards.
    static let mark = "\u{2016}"
}

// MARK: - Scansion

/// Stress patterns and meter. One-syllable words can take either stress, as they do in real verse.
enum Scansion {
    enum Beat: Equatable { case stressed, unstressed, either }

    enum Meter: String, CaseIterable {
        case iambic, trochaic, anapestic, dactylic
        var foot: [Beat] {
            switch self {
            case .iambic: return [.unstressed, .stressed]
            case .trochaic: return [.stressed, .unstressed]
            case .anapestic: return [.unstressed, .unstressed, .stressed]
            case .dactylic: return [.stressed, .unstressed, .unstressed]
            }
        }
        var title: String { rawValue.capitalized }
    }

    struct Line: Equatable {
        var beats: [Beat]
        var meter: Meter?
        var feet: Int
        /// Syllable positions (from 0) where the line goes against its meter.
        var breaks: [Int]
    }

    static func beats(for line: String, pronouncer: Pronouncer = .shared, overrides: [String: Int] = [:]) -> [Beat] {
        var out: [Beat] = []
        for word in Syllables.words(in: line.replacingOccurrences(of: Breath.mark, with: " ")) {
            if overrides[Syllables.normalize(word)] == nil, let s = pronouncer.stresses(word), !s.isEmpty {
                if s.count == 1 { out.append(.either) } else { out.append(contentsOf: s.map { $0 == 0 ? .unstressed : .stressed }) }
            } else {
                let n = Syllables.count(word: word, overrides: overrides)
                if n == 1 { out.append(.either) } else { out.append(contentsOf: Array(repeating: Beat.either, count: n)) }
            }
        }
        return out
    }

    /// The line's words, each with its own beats, so marks can sit over the syllables they belong to.
    static func wordBeats(for line: String, pronouncer: Pronouncer = .shared, overrides: [String: Int] = [:]) -> [(word: String, beats: [Beat])] {
        Syllables.words(in: line.replacingOccurrences(of: Breath.mark, with: " ")).map { word -> (word: String, beats: [Beat]) in
            if overrides[Syllables.normalize(word)] == nil, let s = pronouncer.stresses(word), !s.isEmpty {
                return (word, s.count == 1 ? [.either] : s.map { $0 == 0 ? .unstressed : .stressed })
            }
            let n = Syllables.count(word: word, overrides: overrides)
            return (word, Array(repeating: Beat.either, count: max(1, n)))
        }
    }

    /// Positions where `beats` goes against `meter`, starting the pattern at the first syllable.
    static func mismatches(_ beats: [Beat], _ meter: Meter) -> [Int] {
        beats.enumerated().compactMap { i, b in
            let want = meter.foot[i % meter.foot.count]
            return (b == .either || b == want) ? nil : i
        }
    }

    /// The meter that best fits a set of lines.
    static func dominantMeter(_ lines: [[Beat]]) -> Meter? {
        let scored = Meter.allCases.map { m -> (Meter, Int, Int) in
            let misses = lines.reduce(0) { $0 + mismatches($1, m).count }
            let firm = lines.reduce(0) { $0 + $1.filter { $0 != .either }.count }
            return (m, misses, firm)
        }
        guard let best = scored.min(by: { $0.1 < $1.1 }), best.2 > 0 else { return nil }
        // Only call it a meter when most stressed and unstressed syllables fit.
        return Double(best.1) <= Double(best.2) * 0.25 ? best.0 : nil
    }

    static func scan(_ lines: [String], pronouncer: Pronouncer = .shared, overrides: [String: Int] = [:]) -> [Line] {
        let all = lines.map { beats(for: $0, pronouncer: pronouncer, overrides: overrides) }
        let meter = dominantMeter(all)
        return all.map { b in
            let feet = meter.map { Int((Double(b.count) / Double($0.foot.count)).rounded()) } ?? 0
            return Line(beats: b, meter: meter, feet: feet, breaks: meter.map { mismatches(b, $0) } ?? [])
        }
    }

    /// "x / x /" style marks: / stressed, x unstressed, . either.
    static func marks(_ beats: [Beat]) -> String {
        beats.map { $0 == .stressed ? "/" : ($0 == .unstressed ? "x" : "\u{00B7}") }.joined(separator: " ")
    }

    static func meterName(_ meter: Meter, feet: Int) -> String {
        let names = [1: "monometer", 2: "dimeter", 3: "trimeter", 4: "tetrameter", 5: "pentameter", 6: "hexameter", 7: "heptameter"]
        return "\(meter.title) \(names[feet] ?? "\(feet) feet")"
    }
}

// MARK: - Sound

/// Repeated sounds within a line: alliteration (first consonants) and assonance (stressed vowels).
enum SoundPatterns {
    struct Group: Equatable {
        var kind: Kind
        var sound: String
        /// Word ranges in the line (UTF-16), for highlighting.
        var ranges: [NSRange]
    }

    enum Kind: Equatable { case alliteration, assonance }

    static func groups(in line: String, pronouncer: Pronouncer = .shared) -> [Group] {
        let ns = line as NSString
        var words: [(String, NSRange)] = []
        let regex = try! NSRegularExpression(pattern: "[A-Za-z\u{2019}']+")
        for m in regex.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
            words.append((ns.substring(with: m.range), m.range))
        }
        var allit: [String: [NSRange]] = [:]
        var asson: [String: [NSRange]] = [:]
        // Small words ("the", "and") aren't counted: they repeat in every poem and drown out the pattern.
        for (w, r) in words where w.count > 2 && !stopWords.contains(w.lowercased()) {
            if let c = pronouncer.firstConsonant(w) { allit[c, default: []].append(r) }
            if let v = pronouncer.stressedVowel(w) { asson[v, default: []].append(r) }
        }
        var out: [Group] = []
        for (k, rs) in allit where rs.count >= 2 { out.append(Group(kind: .alliteration, sound: k, ranges: rs)) }
        for (k, rs) in asson where rs.count >= 2 { out.append(Group(kind: .assonance, sound: k, ranges: rs)) }
        return out.sorted { ($0.ranges.first?.location ?? 0) < ($1.ranges.first?.location ?? 0) }
    }

    static let stopWords: Set<String> = [
        "the", "and", "but", "for", "nor", "yet", "with", "that", "this", "these", "those", "from", "into", "onto",
        "their", "them", "they", "then", "than", "there", "was", "were", "are", "his", "her", "hers", "its", "our",
        "your", "you", "not", "all", "who", "what", "when", "where", "which", "have", "has", "had", "will", "would",
    ]
}

// MARK: - Forms

/// Traditional forms the writer can follow. The guide shows the structure and how the poem compares.
enum PoemForm: String, CaseIterable, Identifiable {
    case sonnet, haiku, villanelle, ghazal, pantoum, sestina
    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    var summary: String {
        switch self {
        case .sonnet: return "14 lines of about 10 syllables, rhymed ABAB CDCD EFEF GG."
        case .haiku: return "3 lines of 5, 7 and 5 syllables."
        case .villanelle: return "19 lines: five tercets and a quatrain. Lines 1 and 3 return as refrains, rhymed ABA."
        case .ghazal: return "Couplets. Each second line ends on the same word or phrase as the first couplet."
        case .pantoum: return "Quatrains. Lines 2 and 4 of each stanza become lines 1 and 3 of the next."
        case .sestina: return "Six stanzas of six lines and a three-line envoi. The six end words rotate in a fixed order."
        }
    }

    /// Stanza sizes, for a full poem in this form. Ghazal and pantoum show a typical length.
    var stanzas: [Int] {
        switch self {
        case .sonnet: return [4, 4, 4, 2]
        case .haiku: return [3]
        case .villanelle: return [3, 3, 3, 3, 3, 4]
        case .ghazal: return [2, 2, 2, 2, 2]
        case .pantoum: return [4, 4, 4, 4]
        case .sestina: return [6, 6, 6, 6, 6, 6, 3]
        }
    }

    var lineCount: Int { stanzas.reduce(0, +) }

    /// Target syllables per line, if the form sets one.
    func syllableTarget(line i: Int) -> Int? {
        switch self {
        case .sonnet: return 10
        case .haiku: return [5, 7, 5][safe: i]
        default: return nil
        }
    }

    /// The expected rhyme letter per line, if the form sets one.
    var scheme: [String]? {
        switch self {
        case .sonnet: return "ABABCDCDEFEFGG".map(String.init)
        case .villanelle: return "ABAABAABAABAABAABAA".map(String.init)
        default: return nil
        }
    }

    /// Fills repeated lines the form calls for, leaving lines the writer has already written.
    /// Villanelle: line 1 returns at 6, 12, 18; line 3 at 9, 15, 19. Pantoum: lines 2 and 4 become 1 and 3 of the next stanza.
    func fillRefrains(_ lines: [String]) -> [String] {
        var out = lines
        func ensure(_ n: Int) { while out.count < n { out.append("") } }
        switch self {
        case .villanelle:
            guard lines.count >= 3, !PoemText.isBlank(lines[0]), !PoemText.isBlank(lines[2]) else { return lines }
            ensure(19)
            for i in [5, 11, 17] where PoemText.isBlank(out[i]) { out[i] = lines[0] }
            for i in [8, 14, 18] where PoemText.isBlank(out[i]) { out[i] = lines[2] }
        case .pantoum:
            var i = 0
            while i + 3 < out.count {
                guard !PoemText.isBlank(out[i + 1]), !PoemText.isBlank(out[i + 3]) else { break }
                ensure(i + 8)
                if PoemText.isBlank(out[i + 4]) { out[i + 4] = out[i + 1] }
                if PoemText.isBlank(out[i + 6]) { out[i + 6] = out[i + 3] }
                i += 4
                if i >= 12 { break }
            }
        default:
            return lines
        }
        return out
    }

    /// Lays numbered lines out into this form's stanzas, as a poem body.
    func body(from lines: [String]) -> String {
        var out: [String] = []
        var i = 0
        for (s, size) in stanzas.enumerated() {
            if i >= lines.count { break }
            if s > 0 { out.append("") }
            for _ in 0..<size where i < lines.count {
                out.append(lines[i])
                i += 1
            }
        }
        while i < lines.count { out.append(lines[i]); i += 1 }
        // Trailing empty slots aren't kept.
        while let last = out.last, PoemText.isBlank(last) { out.removeLast() }
        return out.joined(separator: "\n")
    }

    /// Sestina end-word order for stanzas 2 to 6, as positions of the first stanza's end words.
    static let sestinaOrder: [[Int]] = [
        [6, 1, 5, 2, 4, 3], [3, 6, 4, 1, 2, 5], [5, 3, 2, 6, 1, 4], [4, 5, 1, 3, 6, 2], [2, 4, 6, 5, 3, 1],
    ]
}

/// How a poem compares with its form, line by line.
enum FormCheck {
    struct Note: Equatable {
        var line: Int
        var text: String
    }

    static func notes(for form: PoemForm, lines: [String], overrides: [String: Int] = [:]) -> [Note] {
        var out: [Note] = []
        let rhyme = RhymeScheme.letters(for: lines)
        for (i, line) in lines.enumerated() {
            if let target = form.syllableTarget(line: i) {
                let n = Syllables.count(line: line, overrides: overrides)
                if (form == .haiku) ? (n != target) : (abs(n - target) > 1) {
                    out.append(Note(line: i + 1, text: "about \(n) syllables; the form asks for \(target)"))
                }
            }
        }
        if let scheme = form.scheme {
            // Lines that should rhyme with each other but don't.
            var groups: [String: [Int]] = [:]
            for (i, l) in scheme.enumerated() where i < lines.count { groups[l, default: []].append(i) }
            for (_, idx) in groups where idx.count > 1 {
                let first = rhyme.letters[idx[0]]
                for i in idx.dropFirst() where rhyme.letters[i] != first {
                    out.append(Note(line: i + 1, text: "doesn\u{2019}t rhyme with line \(idx[0] + 1)"))
                }
            }
        }
        if lines.count > form.lineCount, form != .ghazal, form != .pantoum {
            out.append(Note(line: form.lineCount + 1, text: "the form has \(form.lineCount) lines"))
        }
        return out.sorted { $0.line < $1.line }
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
