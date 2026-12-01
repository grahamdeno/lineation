import Foundation

/// The writer's own syllable counts for words the estimate gets wrong. Stored on this iPhone.
@MainActor
final class SyllableOverrides: ObservableObject {
    static let shared = SyllableOverrides()
    private let key = "syllableOverrides"
    private let defaults: UserDefaults

    @Published private(set) var counts: [String: Int]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        counts = defaults.dictionary(forKey: key) as? [String: Int] ?? [:]
    }

    func set(_ count: Int, for word: String) {
        let w = Syllables.normalize(word)
        guard !w.isEmpty else { return }
        counts[w] = max(1, min(count, 12))
        defaults.set(counts, forKey: key)
    }

    func reset(_ word: String) {
        counts[Syllables.normalize(word)] = nil
        defaults.set(counts, forKey: key)
    }

    func resetAll() {
        counts = [:]
        defaults.removeObject(forKey: key)
    }
}
