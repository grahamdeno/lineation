import AppIntents
import Foundation

/// Quick capture: start a poem from Siri, Spotlight, the Shortcuts app or the Action button.
/// The request waits here until the notebook is on screen to open it.
@MainActor
final class QuickCapture: ObservableObject {
    static let shared = QuickCapture()

    struct Request: Equatable {
        let id = UUID()
        /// A first line passed in by a shortcut or dictation. Kept as poem text only, never acted on.
        let firstLine: String?
        /// Today's line, from the widget: shown above the new poem, never in it.
        var epigraph: Epigraphs.Epigraph? = nil
    }

    @Published var pending: Request?

    func request(firstLine: String?, epigraph: Epigraphs.Epigraph? = nil) {
        pending = Request(firstLine: Self.clean(firstLine), epigraph: epigraph)
    }

    /// A captured line, tidied: no surrounding space, line breaks kept, nothing over 2,000 characters.
    nonisolated static func clean(_ text: String?) -> String? {
        guard let text else { return nil }
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }
        return String(t.prefix(2_000))
    }
}

/// "Start a poem": opens Lineation on a new poem in the current notebook, with the cursor in the poem.
struct StartPoemIntent: AppIntent {
    static let title: LocalizedStringResource = "Start a poem"
    static let description = IntentDescription("Opens Lineation on a new poem in the notebook you last used, ready for the first line.")
    static let openAppWhenRun = true

    @Parameter(title: "First line", description: "A line to start the poem with. Leave it empty to start blank.")
    var firstLine: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Start a poem with \(\.$firstLine)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        QuickCapture.shared.request(firstLine: firstLine)
        return .result()
    }
}

struct LineationShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartPoemIntent(),
                    phrases: ["Start a poem in \(.applicationName)",
                              "New poem in \(.applicationName)",
                              "Catch a line in \(.applicationName)"],
                    shortTitle: "Start a poem",
                    systemImageName: "square.and.pencil")
    }
}
