import Combine
import SwiftData
import SwiftUI
import UIKit

@main
struct LineationApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var unlock = UnlockStore()
    /// Nil only if the notebook couldn't be opened: then a calm page explains, instead of the app quitting.
    /// The store on disk is never touched or replaced, so the poems are still there for a later build.
    private let container: ModelContainer?
    /// Set only by UI tests: "-LNAppearance dark" or "light".
    private let forcedScheme: ColorScheme?

    init() {
        let defaults = UserDefaults.standard
        let inMemory = defaults.bool(forKey: "LNInMemory")
        let config = ModelConfiguration(isStoredInMemoryOnly: inMemory)
        NotebookExport.clearShared()
        container = try? ModelContainer(for: Poem.self, PoemVersion.self, Notebook.self, configurations: config)
        #if DEBUG
        if let container { DemoData.seedIfAsked(container) }
        if defaults.bool(forKey: "LNResetTips") { defaults.removeObject(forKey: "tipGutterSeen") }
        if defaults.bool(forKey: "LNResetPressSetup") { defaults.removeObject(forKey: "pressSetupDone") }
        #endif
        // Build 1015 made "Name on the page" the one switch: a writer who had turned the name off keeps it off.
        if defaults.object(forKey: "pressShowName") as? Bool == false {
            defaults.removeObject(forKey: "writerName")
        }
        defaults.removeObject(forKey: "pressShowName")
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
        // Scaled to the person's text size, so titles grow with everything else.
        let large = UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: Theme.serif(34, weight: .medium))
        let inline = UIFontMetrics(forTextStyle: .headline).scaledFont(for: Theme.serif(17, weight: .semibold), maximumPointSize: 28)
        bar.largeTitleTextAttributes = [.font: large, .foregroundColor: Theme.text]
        bar.titleTextAttributes = [.font: inline, .foregroundColor: Theme.text]
    }

    var body: some Scene {
        WindowGroup {
            if let container {
                RootView()
                    .environmentObject(unlock)
                    .tint(Color(uiColor: Theme.accent))
                    .preferredColorScheme(forcedScheme)
                    .modelContainer(container)
            } else {
                NotebookUnavailableView()
                    .tint(Color(uiColor: Theme.accent))
                    .preferredColorScheme(forcedScheme)
            }
        }
    }
}

/// Shows the welcome the first time, then the notebook.
struct RootView: View {
    @AppStorage("hasSeenWelcome") private var hasSeenWelcome = false
    @State private var showWelcome: Bool
    @State private var startAction: NotebookView.StartAction?
    @ObservedObject private var capture = QuickCapture.shared
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var context

    init() {
        let d = UserDefaults.standard
        // A shortcut that launched the app means the person already knows it: no welcome.
        let capturing = QuickCapture.shared.pending != nil || d.string(forKey: "LNSimulateCapture") != nil
        _showWelcome = State(initialValue: !capturing && (!d.bool(forKey: "hasSeenWelcome") || d.bool(forKey: "LNShowWelcome")))
    }

    var body: some View {
        NotebookView(startAction: $startAction)
            // The lock (off unless the writer turns it on) covers everything, sheets included.
            .onAppear {
                // A line written on the lock page becomes a new poem; nothing is shown before unlocking.
                AppLock.shared.saveQuickLine = { text in
                    context.insert(Poem(body: text))
                    try? context.save()
                }
                AppLock.shared.launched()
            }
            .onChange(of: scenePhase) { AppLock.shared.phaseChanged(to: scenePhase) }
            .onReceive(capture.$pending.compactMap { $0 }) { _ in
                // Starting a poem from a shortcut means the person already knows the app: skip the welcome.
                // onReceive runs as the request arrives, before the notebook takes it.
                if showWelcome {
                    hasSeenWelcome = true
                    showWelcome = false
                    // If the welcome was still sliding in, dismiss it again once it has landed.
                    Task {
                        try? await Task.sleep(for: .milliseconds(600))
                        showWelcome = false
                    }
                }
            }
            .onAppear {
                // A shortcut that launched the app arrives before this view does.
                if capture.pending != nil && showWelcome {
                    hasSeenWelcome = true
                    showWelcome = false
                }
            }
            #if DEBUG
            .onAppear {
                if let line = UserDefaults.standard.string(forKey: "LNSimulateCapture") {
                    QuickCapture.shared.request(firstLine: line == "blank" ? nil : line)
                }
            }
            #endif
            .onChange(of: hasSeenWelcome) {
                // "Show the welcome again": wait for any open sheet to close first.
                guard !hasSeenWelcome else { return }
                Task {
                    try? await Task.sleep(for: .milliseconds(700))
                    showWelcome = true
                }
            }
            .fullScreenCover(isPresented: $showWelcome) {
                WelcomeView { action in
                    hasSeenWelcome = true
                    showWelcome = false
                    startAction = action
                }
            }
    }
}

/// The Home Screen quick action: hold the icon, choose New poem.
enum QuickActions {
    static let newPoem = "com.grahamdeno.lineation.newPoem"

    @MainActor static func install() {
        UIApplication.shared.shortcutItems = [
            UIApplicationShortcutItem(type: newPoem, localizedTitle: "New poem", localizedSubtitle: nil,
                                      icon: UIApplicationShortcutIcon(systemImageName: "square.and.pencil"), userInfo: nil),
        ]
    }

    /// A quick action goes through the same path as Siri and the Action button: a new poem, cursor in it.
    @MainActor static func handle(_ item: UIApplicationShortcutItem) -> Bool {
        guard item.type == newPoem else { return false }
        QuickCapture.shared.request(firstLine: nil)
        return true
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        QuickActions.install()
        return true
    }

    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: nil, sessionRole: session.role)
        config.delegateClass = QuickActionSceneDelegate.self
        return config
    }
}

final class QuickActionSceneDelegate: NSObject, UIWindowSceneDelegate {
    /// Launched from the quick action: the request waits until the notebook is on screen.
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        if let item = connectionOptions.shortcutItem { _ = QuickActions.handle(item) }
    }

    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem,
                     completionHandler: @escaping (Bool) -> Void) {
        completionHandler(QuickActions.handle(shortcutItem))
    }
}


/// Shown only if the notebook on this iPhone couldn't be opened. Nothing is deleted or replaced.
struct NotebookUnavailableView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Lineation couldn\u{2019}t open your notebook")
                    .font(.poem(.title, weight: 500))
                    .foregroundStyle(Color.lnText)
                    .accessibilityAddTraits(.isHeader)
                Text("Your poems are still on this iPhone; nothing has been deleted or changed. Restart your iPhone and open Lineation again. If this keeps happening, write to us and we\u{2019}ll help you get your poems back.")
                    .foregroundStyle(Color.lnText)
                    .fixedSize(horizontal: false, vertical: true)
                Link("Get help", destination: Links.support)
                    .font(.headline)
                    .foregroundStyle(Color.lnAccent)
                    .frame(minHeight: 44)
            }
            .padding(Spacing.page)
            .padding(.top, 60)
        }
        .background(Color.lnGround.ignoresSafeArea())
    }
}
