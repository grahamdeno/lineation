#if DEBUG
import Foundation
import SwiftData

/// Sample poems for the UI/UX audit walk. Debug builds only; release builds never contain this file's code.
/// Launch with "-LNDemoData heavy" (and "-LNInMemory YES") to fill an in-memory notebook.
enum DemoData {
    /// A fixed date so every run shows the same months and dates.
    static let anchor: Date = {
        var c = DateComponents()
        c.year = 2026; c.month = 11; c.day = 30; c.hour = 9
        return Calendar(identifier: .gregorian).date(from: c) ?? .now
    }()

    static func seedIfAsked(_ container: ModelContainer) {
        guard UserDefaults.standard.string(forKey: "LNDemoData") == "heavy" else { return }
        let context = ModelContext(container)
        let season = Notebook(name: "Winter", createdAt: anchor.addingTimeInterval(-86_400 * 200))
        let long = Notebook(name: "Poems for my grandmother, written over the long summer at the lake house",
                            createdAt: anchor.addingTimeInterval(-86_400 * 100))
        context.insert(season)
        context.insert(long)

        var made: [Poem] = []
        func add(_ title: String, _ body: String, daysAgo: Double, notebook: Notebook? = nil, pressed: Bool = false) {
            let p = Poem(title: title, body: body, firstWritten: anchor.addingTimeInterval(-86_400 * (daysAgo + 3)))
            p.updatedAt = anchor.addingTimeInterval(-86_400 * daysAgo)
            p.notebook = notebook
            if pressed { p.pressedAt = p.updatedAt }
            context.insert(p)
            let v = PoemVersion(title: title, body: body, savedAt: p.updatedAt)
            context.insert(v)
            p.versions.append(v)
            made.append(p)
        }

        add("The longest title anyone has ever given a poem, because the writer wanted the whole first stanza to sit up there where the title goes and nobody stopped them",
            "A short poem\nunder a very long title.", daysAgo: 1, notebook: long)
        add("Word", "Supercalifragilisticexpialidociousantidisestablishmentarianism\nis one word, fifty-seven letters long, near enough.", daysAgo: 2)
        add("Marea baja", "El puerto se vacía como un aliento contenido,\nlos barcos se apoyan en sus propios reflejos.", daysAgo: 3, notebook: season)
        add("干潮", "港は止めた息のように空になる\n船は自分の影にもたれている", daysAgo: 4)
        add("جزر", "الميناء يفرغ كنفس محبوس\nالقوارب تستند إلى ظلالها", daysAgo: 5)
        add("Отлив", "Гавань пустеет, как задержанное дыхание,\nлодки опираются на свои отражения.", daysAgo: 6)
        add("🌊 Tide 🌙", "The moon 🌙 pulls\nthe sea 🌊 a little closer.", daysAgo: 7, pressed: true)
        add("A link", "example dot com slash a-very-long-address/that-keeps-going/and-going/until-it-wraps-without-a-break", daysAgo: 8)
        add("", "A poem with no title\nstill gets a card.", daysAgo: 9)
        let longBody = (1...140).map { i in i % 9 == 0 ? "" : "Line \(i) of a long poem that goes on past any single card" }
            .joined(separator: "\n")
        add("A very long poem", longBody, daysAgo: 10, notebook: season, pressed: true)

        let openings = ["The kettle starts before I do", "Snow keeps its own counsel", "My father's hands on the wheel",
                        "Late light in the stairwell", "The dog knows the hour", "Rain on the shed roof",
                        "What the river said back", "A list of small mercies"]
        for i in 0..<300 {
            let o = openings[i % openings.count]
            add("\(o) \(i + 1)", "\(o),\nand then the second line,\nand a third to close it.",
                daysAgo: Double(11 + i), notebook: i % 5 == 0 ? season : nil, pressed: i % 4 == 0)
        }
        try? context.save()
        UserDefaults.standard.set(true, forKey: "hasSeenWelcome")
    }
}
#endif
