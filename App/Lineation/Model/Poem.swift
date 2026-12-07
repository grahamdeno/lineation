import Foundation
import SwiftData

/// One poem. Everything is stored on this iPhone only.
/// The body keeps the writer's line breaks exactly; a blank line is a stanza break.
@Model
final class Poem {
    var id: UUID = UUID()
    var title: String = ""
    var body: String = ""
    var firstWritten: Date = Date()
    var updatedAt: Date = Date()
    var pressedAt: Date?
    /// Lines cut from the poem, kept in the margin until the writer puts them back.
    var ghostLines: [String] = []
    @Relationship(deleteRule: .cascade, inverse: \PoemVersion.poem)
    var versions: [PoemVersion] = []
    /// The notebook this poem belongs to. Nil means it's only in All poems.
    var notebook: Notebook?
    /// A traditional form the writer chose to follow (PoemForm raw value), if any.
    var form: String?
    /// The example poem from the welcome. It's marked in the Notebook and its cards show no name or date.
    var isExample: Bool = false
    /// Set when the poem is moved to the Wastebasket; it's removed for good 30 days later. Added 2026-12-07
    /// with a default of nil, so existing poems open unchanged (a lightweight migration).
    var deletedAt: Date?

    init(title: String = "", body: String = "", firstWritten: Date = .now) {
        self.id = UUID()
        self.title = title
        self.body = body
        self.firstWritten = firstWritten
        self.updatedAt = firstWritten
    }

    var displayTitle: String {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "Untitled" : t
    }

    var sortedVersions: [PoemVersion] {
        versions.sorted { $0.savedAt < $1.savedAt }
    }

    var latestVersion: PoemVersion? {
        versions.max { $0.savedAt < $1.savedAt }
    }

    var poemForm: PoemForm? {
        get { form.flatMap(PoemForm.init(rawValue:)) }
        set { form = newValue?.rawValue }
    }
}

/// A notebook of poems. Deleting a notebook keeps its poems in All poems.
@Model
final class Notebook {
    var id: UUID = UUID()
    var name: String = ""
    var createdAt: Date = Date()
    /// The cover color's name (NotebookCover raw value); empty means no color. Added 2026-12-07 with a default,
    /// so existing notebooks open unchanged (a lightweight migration).
    var coverName: String = ""
    /// A short description shown under the notebook's name. Added 2026-12-07 with a default.
    var blurb: String = ""
    /// Set when the notebook is moved to the Wastebasket. Its poems stay in All poems meanwhile. Added 2026-12-07.
    var deletedAt: Date?
    @Relationship(deleteRule: .nullify, inverse: \Poem.notebook)
    var poems: [Poem] = []

    init(name: String, createdAt: Date = .now) {
        self.id = UUID()
        self.name = name
        self.createdAt = createdAt
    }
}

/// A saved state of a poem. Saved automatically as the writer works, or kept on purpose.
@Model
final class PoemVersion {
    var id: UUID = UUID()
    var savedAt: Date = Date()
    var title: String = ""
    var body: String = ""
    var kept: Bool = false
    var poem: Poem?

    init(title: String, body: String, savedAt: Date = .now, kept: Bool = false) {
        self.id = UUID()
        self.title = title
        self.body = body
        self.savedAt = savedAt
        self.kept = kept
    }
}
