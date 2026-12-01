import SwiftData
import SwiftUI

@main
struct LineationApp: App {
    @StateObject private var unlock = UnlockStore()

    var body: some Scene {
        WindowGroup {
            NotebookView()
                .environmentObject(unlock)
                .tint(Color(uiColor: Theme.accent))
        }
        .modelContainer(for: [Poem.self, PoemVersion.self])
    }
}
