import SwiftData
import SwiftUI

@main
struct LineationApp: App {
    @StateObject private var unlock = UnlockStore()
    private let container: ModelContainer
    /// Set only by UI tests: "-LNAppearance dark" or "light".
    private let forcedScheme: ColorScheme?

    init() {
        let defaults = UserDefaults.standard
        let inMemory = defaults.bool(forKey: "LNInMemory")
        let config = ModelConfiguration(isStoredInMemoryOnly: inMemory)
        do {
            container = try ModelContainer(for: Poem.self, PoemVersion.self, configurations: config)
        } catch {
            fatalError("Lineation couldn't open its notebook: \(error)")
        }
        switch defaults.string(forKey: "LNAppearance") {
        case "dark": forcedScheme = .dark
        case "light": forcedScheme = .light
        default: forcedScheme = nil
        }
    }

    var body: some Scene {
        WindowGroup {
            NotebookView()
                .environmentObject(unlock)
                .tint(Color(uiColor: Theme.accent))
                .preferredColorScheme(forcedScheme)
        }
        .modelContainer(container)
    }
}
