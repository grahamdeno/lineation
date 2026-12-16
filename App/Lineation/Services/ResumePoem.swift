import Foundation

/// Leaving Lineation in the middle of a poem: if it's opened again within five minutes, it comes back to that poem.
/// Only the poem's id and the time are kept, with the app's settings.
enum ResumePoem {
    static let window: TimeInterval = 5 * 60

    static func leftOpen(_ id: UUID, at date: Date = .now, defaults d: UserDefaults = .standard) {
        d.set(id.uuidString, forKey: "resumePoemID")
        d.set(date.timeIntervalSince1970, forKey: "resumePoemAt")
    }

    static func clear(defaults d: UserDefaults = .standard) {
        d.removeObject(forKey: "resumePoemID")
        d.removeObject(forKey: "resumePoemAt")
    }

    /// The poem to reopen, if it was left less than five minutes ago. Taking it clears it.
    static func take(now: Date = .now, defaults d: UserDefaults = .standard) -> UUID? {
        defer { clear(defaults: d) }
        guard let s = d.string(forKey: "resumePoemID"), let id = UUID(uuidString: s) else { return nil }
        let at = d.double(forKey: "resumePoemAt")
        guard now.timeIntervalSince1970 - at < window, now.timeIntervalSince1970 >= at else { return nil }
        return id
    }
}
