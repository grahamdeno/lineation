import SwiftData
import SwiftUI
import UIKit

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
            container = try ModelContainer(for: Poem.self, PoemVersion.self, Notebook.self, configurations: config)
        } catch {
            fatalError("Lineation couldn't open its notebook: \(error)")
        }
        #if DEBUG
        DemoData.seedIfAsked(container)
        #endif
        switch defaults.string(forKey: "LNAppearance") {
        case "dark": forcedScheme = .dark
        case "light": forcedScheme = .light
        default: forcedScheme = nil
        }
        Fonts.register()
        Self.styleNavigationBars()
        // Load the pronouncing dictionary early so the first counts don't wait for it.
        DispatchQueue.global(qos: .utility).async { Pronouncer.shared.load() }
    }

    /// Serif titles in the navigation bar, to match the page.
    private static func styleNavigationBars() {
        let bar = UINavigationBar.appearance()
        bar.largeTitleTextAttributes = [.font: Theme.serif(34, weight: .medium), .foregroundColor: Theme.text]
        bar.titleTextAttributes = [.font: Theme.serif(17, weight: .semibold), .foregroundColor: Theme.text]
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(unlock)
                .tint(Color(uiColor: Theme.accent))
                .preferredColorScheme(forcedScheme)
        }
        .modelContainer(container)
    }
}

/// Shows the welcome the first time, then the notebook.
struct RootView: View {
    @AppStorage("hasSeenWelcome") private var hasSeenWelcome = false
    @State private var showWelcome: Bool
    @State private var startAction: NotebookView.StartAction?

    init() {
        let d = UserDefaults.standard
        _showWelcome = State(initialValue: !d.bool(forKey: "hasSeenWelcome") || d.bool(forKey: "LNShowWelcome"))
    }

    var body: some View {
        NotebookView(startAction: $startAction)
            .fullScreenCover(isPresented: $showWelcome) {
                WelcomeView { action in
                    hasSeenWelcome = true
                    showWelcome = false
                    startAction = action
                }
            }
    }
}
