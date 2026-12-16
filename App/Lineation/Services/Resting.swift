import Foundation

/// Let it rest: a poem leaves the list for a week, then comes back as a card at the top of All poems.
/// No notification and no count. Stored with the app's settings, keyed by the poem's id.
enum Resting {
    private static let key = "restUntil"
    static let week: TimeInterval = 7 * 86_400

    private static func all(_ d: UserDefaults) -> [String: Double] {
        (d.dictionary(forKey: key) as? [String: Double]) ?? [:]
    }

    static func rest(_ id: UUID, now: Date = .now, defaults d: UserDefaults = .standard) {
        var a = all(d)
        a[id.uuidString] = now.addingTimeInterval(week).timeIntervalSince1970
        d.set(a, forKey: key)
    }

    static func wake(_ id: UUID, defaults d: UserDefaults = .standard) {
        var a = all(d)
        a[id.uuidString] = nil
        d.set(a, forKey: key)
    }

    /// Every poem still resting, read once.
    static func restingIDs(now: Date = .now, defaults d: UserDefaults = .standard) -> Set<UUID> {
        let t = now.timeIntervalSince1970
        return Set(all(d).compactMap { t < $0.value ? UUID(uuidString: $0.key) : nil })
    }

    /// Out of the list: its week isn't over.
    static func isResting(_ id: UUID, now: Date = .now, defaults d: UserDefaults = .standard) -> Bool {
        guard let until = all(d)[id.uuidString] else { return false }
        return now.timeIntervalSince1970 < until
    }

    /// Its week is over and the writer hasn't looked yet.
    static func isBack(_ id: UUID, now: Date = .now, defaults d: UserDefaults = .standard) -> Bool {
        guard let until = all(d)[id.uuidString] else { return false }
        return now.timeIntervalSince1970 >= until
    }
}
