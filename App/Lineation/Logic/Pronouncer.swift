import Foundation

/// Pronunciations from the CMU Pronouncing Dictionary (bundled, BSD license), used for syllables, stress,
/// rhyme and sound. Words it doesn't know fall back to spelling rules. Everything stays on the phone.
final class Pronouncer: @unchecked Sendable {
    static let shared = Pronouncer()

    private let lock = NSLock()
    private var map: [String: [String]] = [:]
    private var loaded = false
    private var rhymeIndex: [String: [String]]?

    /// Vowel phones carry a stress digit: 0 unstressed, 1 primary, 2 secondary.
    static func isVowel(_ phone: String) -> Bool { phone.last?.isNumber == true }
    static func bare(_ phone: String) -> String { phone.filter { !$0.isNumber } }

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    private let bundle: Bundle

    /// Loads the dictionary once. Safe to call from any thread.
    func load() {
        lock.lock()
        defer { lock.unlock() }
        guard !loaded else { return }
        loaded = true
        guard let url = bundle.url(forResource: "cmudict", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return }
        var m: [String: [String]] = [:]
        m.reserveCapacity(130_000)
        text.enumerateLines { line, _ in
            guard let space = line.firstIndex(of: " ") else { return }
            let word = String(line[..<space])
            let phones = line[line.index(after: space)...].split(separator: " ").map(String.init)
            m[word] = phones
        }
        map = m
    }

    var isLoaded: Bool {
        lock.lock(); defer { lock.unlock() }
        return loaded && !map.isEmpty
    }

    /// Lowercased word with letters and apostrophes only, as the dictionary spells it.
    static func key(_ word: String) -> String {
        String(word.lowercased().unicodeScalars
            .map { $0 == "\u{2019}" ? "'" : Character($0) }
            .filter { $0.isLetter || $0 == "'" })
            .trimmingCharacters(in: CharacterSet(charactersIn: "'"))
    }

    func phones(_ word: String) -> [String]? {
        load()
        let k = Self.key(word)
        guard !k.isEmpty else { return nil }
        lock.lock(); defer { lock.unlock() }
        if let p = map[k] { return p }
        let noApostrophe = k.replacingOccurrences(of: "'", with: "")
        return map[noApostrophe]
    }

    func syllables(_ word: String) -> Int? {
        phones(word).map { $0.filter(Self.isVowel).count }
    }

    /// Stress per syllable: 0, 1 or 2.
    func stresses(_ word: String) -> [Int]? {
        phones(word).map { $0.filter(Self.isVowel).compactMap { $0.last?.wholeNumberValue } }
    }

    /// The sound a rhyme has to match: from the last stressed vowel to the end, without stress digits.
    func rhymeKey(_ word: String) -> String? {
        guard let p = phones(word), !p.isEmpty else { return nil }
        let start = p.lastIndex { Self.isVowel($0) && $0.last != "0" } ?? p.lastIndex(where: Self.isVowel) ?? 0
        return p[start...].map(Self.bare).joined(separator: " ")
    }

    /// The first consonant sound, for alliteration. Nil when the word starts with a vowel sound.
    func firstConsonant(_ word: String) -> String? {
        guard let first = phones(word)?.first, !Self.isVowel(first) else { return nil }
        return first
    }

    /// The vowel sound of the stressed syllable, for assonance.
    func stressedVowel(_ word: String) -> String? {
        guard let p = phones(word) else { return nil }
        let v = p.first { Self.isVowel($0) && $0.last == "1" } ?? p.first(where: Self.isVowel)
        return v.map(Self.bare)
    }

    /// True when the word has a stressed syllable. Unstressed words ("the", "a") have no useful rhymes.
    func hasStress(_ word: String) -> Bool {
        stresses(word)?.contains { $0 > 0 } ?? true
    }

    /// Words that rhyme with `word`, from the dictionary.
    func rhymes(for word: String, limit: Int = 200) -> [String] {
        guard let key = rhymeKey(word) else { return [] }
        let k = Self.key(word)
        return Array(index()[key, default: []].filter { $0 != k && !Blocklist.blocks($0) }.prefix(limit))
    }

    /// Near rhymes: the same final vowel sound with a different ending.
    func nearRhymes(for word: String, limit: Int = 200) -> [String] {
        guard let key = rhymeKey(word), let vowel = key.split(separator: " ").first else { return [] }
        let k = Self.key(word)
        var out: [String] = []
        for (rk, words) in index() where rk != key && rk.split(separator: " ").first == vowel {
            out.append(contentsOf: words.filter { $0 != k && !Blocklist.blocks($0) })
            if out.count >= limit * 3 { break }
        }
        return Array(out.sorted { $0.count < $1.count }.prefix(limit))
    }

    /// Sound-alikes: the same first consonant and stressed vowel.
    func soundAlikes(for word: String, limit: Int = 200) -> [String] {
        guard let c = firstConsonant(word), let v = stressedVowel(word) else { return [] }
        let k = Self.key(word)
        load()
        lock.lock()
        let all = map
        lock.unlock()
        var out: [String] = []
        for (w, p) in all where w != k && p.first == c && !Blocklist.blocks(w) {
            let sv = p.first { Self.isVowel($0) && $0.last == "1" }.map(Self.bare)
            if sv == v { out.append(w) }
            if out.count >= limit * 3 { break }
        }
        return Array(out.sorted { $0.count < $1.count }.prefix(limit))
    }

    private func index() -> [String: [String]] {
        load()
        lock.lock(); defer { lock.unlock() }
        if let r = rhymeIndex { return r }
        var r: [String: [String]] = [:]
        for (w, p) in map where !w.contains("'") {
            let start = p.lastIndex { Self.isVowel($0) && $0.last != "0" } ?? p.lastIndex(where: Self.isVowel) ?? 0
            r[p[start...].map(Self.bare).joined(separator: " "), default: []].append(w)
        }
        for k in r.keys { r[k]?.sort { $0.count == $1.count ? $0 < $1 : $0.count < $1.count } }
        rhymeIndex = r
        return r
    }
}
