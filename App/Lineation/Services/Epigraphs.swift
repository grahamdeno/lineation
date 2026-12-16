import Foundation

/// Today's line, when a poem is started from it, sits above the poem as a quiet epigraph: another poet's words,
/// kept apart from the writer's own. It never enters the poem, the Margin or a pressed page.
/// Stored on this iPhone with the app's settings, keyed by the poem's id; hiding it removes it.
enum Epigraphs {
    struct Epigraph: Equatable {
        let text: String
        let poet: String
    }

    private static let key = "epigraphs"

    static func get(_ poemID: UUID, defaults: UserDefaults = .standard) -> Epigraph? {
        guard let all = defaults.dictionary(forKey: key) as? [String: [String]],
              let pair = all[poemID.uuidString], pair.count == 2 else { return nil }
        return Epigraph(text: pair[0], poet: pair[1])
    }

    static func set(_ epigraph: Epigraph?, for poemID: UUID, defaults: UserDefaults = .standard) {
        var all = (defaults.dictionary(forKey: key) as? [String: [String]]) ?? [:]
        all[poemID.uuidString] = epigraph.map { [$0.text, $0.poet] }
        defaults.set(all, forKey: key)
    }
}
