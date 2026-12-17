import AppIntents
import Foundation

/// Opens Lineation on a new poem. Used by the Home Screen widget (with the day's line as the poem's epigraph) and
/// by the Lock Screen and Control Center control. It runs in the app; the widget itself holds no poems.
struct NewPoemIntent: AppIntent {
    static let title: LocalizedStringResource = "New poem"
    static let description = IntentDescription("Opens Lineation on a new poem.")
    static let openAppWhenRun = true
    static let isDiscoverable = false

    @Parameter(title: "Epigraph") var epigraph: String?
    @Parameter(title: "Poet") var poet: String?

    init() {}

    init(epigraph: String?, poet: String?) {
        self.epigraph = epigraph
        self.poet = poet
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        #if !LINEATION_WIDGETS
        var e: Epigraphs.Epigraph?
        if let epigraph, let poet, !epigraph.isEmpty {
            e = Epigraphs.Epigraph(text: String(epigraph.prefix(300)), poet: String(poet.prefix(120)))
        }
        QuickCapture.shared.request(firstLine: nil, epigraph: e)
        #endif
        return .result()
    }
}
