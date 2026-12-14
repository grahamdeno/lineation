import LocalAuthentication
import SwiftUI
import UIKit

/// Locks Lineation behind Face ID (or Touch ID, or the iPhone passcode as a fallback). Off until the writer turns
/// it on. The lock is its own window above everything, sheets included, so no poem shows while it's locked or in
/// the app switcher. Nothing about it leaves the phone.
@MainActor
final class AppLock: ObservableObject {
    static let shared = AppLock()

    @Published var enabled = UserDefaults.standard.bool(forKey: "lockEnabled") {
        didSet { UserDefaults.standard.set(enabled, forKey: "lockEnabled") }
    }
    /// Seconds away before the app locks again: 0 (immediately), 60 or 300.
    @Published var lockAfter = (UserDefaults.standard.object(forKey: "lockAfter") as? Double) ?? 60 {
        didSet { UserDefaults.standard.set(lockAfter, forKey: "lockAfter") }
    }

    @Published private(set) var locked = false
    @Published var message: String?
    private var state = LockState()
    private var authenticating = false
    private var window: UIWindow?
    private weak var previousKey: UIWindow?
    private var didLaunch = false

    /// Whether this iPhone can lock at all (it needs a passcode set).
    var canLock: Bool { LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) }

    /// "Face ID", "Touch ID" or "Passcode", for the words on screen. Worked out once.
    lazy var methodName: String = {
        let c = LAContext()
        _ = c.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch c.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        default: return "Passcode"
        }
    }()

    /// True when the app should ask again after being away: when the time away reaches the chosen time.
    nonisolated static func shouldLock(backgroundedAt: Date?, now: Date, after: Double) -> Bool {
        guard let backgroundedAt else { return false }
        return now.timeIntervalSince(backgroundedAt) >= after
    }

    // MARK: Turning it on and off

    /// Turning the lock on asks once, so the writer knows it works before relying on it. It doesn't lock now.
    func setEnabled(_ on: Bool) async {
        message = nil
        guard on else { enabled = false; return }
        guard canLock else {
            message = "Set a passcode for this iPhone in Settings first; the lock needs one."
            return
        }
        if await evaluate(reason: "Turn on the lock for your poems") {
            state = LockState()
            enabled = true
        }
    }

    // MARK: The app's life

    func launched() {
        guard !didLaunch else { return }
        didLaunch = true
        apply(.launched)
    }

    func phaseChanged(to phase: ScenePhase) {
        switch phase {
        case .background: apply(.background(.now))
        case .inactive: apply(.inactive)
        case .active: apply(.active(.now))
        @unknown default: break
        }
    }

    private func apply(_ event: LockEvent) {
        guard enabled else { return }
        let out = LockState.step(state, event, lockAfter: lockAfter, authenticating: authenticating)
        state = out.state
        locked = state.locked
        switch out.cover {
        case .show: showCover()
        case .hide: hideCover()
        case .keep: break
        }
        if out.prompt { Task { await unlock() } }
    }

    func unlock() async {
        guard locked, !authenticating else { return }
        if await evaluate(reason: "Unlock your poems") {
            state.locked = false
            locked = false
            message = nil
            hideCover()
        }
    }

    private func evaluate(reason: String) async -> Bool {
        authenticating = true
        defer { authenticating = false }
        let context = LAContext()
        context.localizedFallbackTitle = "Use Passcode"
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch {
            switch (error as? LAError)?.code {
            case .userCancel?, .appCancel?, .systemCancel?:
                message = nil
            case .passcodeNotSet?:
                message = "Set a passcode for this iPhone in Settings to unlock your poems."
            default:
                message = "That didn\u{2019}t work. Try again."
            }
            return false
        }
    }

    // MARK: The cover window

    private func showCover() {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        // Once locked, nothing keeps typing into a hidden poem: close the keyboard in every other window.
        // (A moment in Control Center leaves the keyboard where it was.)
        if state.locked || state.backgroundedAt != nil {
            for w in scene.windows where w !== window { w.endEditing(true) }
        }
        if let window { window.isHidden = false; return }
        previousKey = scene.windows.first(where: \.isKeyWindow)
        let w = UIWindow(windowScene: scene)
        w.windowLevel = .alert + 1
        let host = UIHostingController(rootView: LockView().environmentObject(self))
        // VoiceOver stays on the lock page; nothing under it can be reached.
        host.view.accessibilityViewIsModal = true
        w.rootViewController = host
        w.makeKeyAndVisible()
        window = w
    }

    private func hideCover() {
        guard window != nil else { return }
        window?.isHidden = true
        window = nil
        // Hand key status back, so taps in the poem focus it as before.
        previousKey?.makeKey()
    }
}

/// The lock as plain state, so every sequence of app events can be tested without a phone.
struct LockState: Equatable {
    var locked = false
    /// Ask for Face ID the next time the app becomes active (after launch or a real trip to the background).
    var promptWhenActive = false
    var backgroundedAt: Date?

    enum Cover: Equatable { case show, hide, keep }

    static func step(_ s: LockState, _ e: LockEvent, lockAfter: Double, authenticating: Bool)
        -> (state: LockState, cover: Cover, prompt: Bool) {
        var n = s
        switch e {
        case .launched:
            n.locked = true
            n.promptWhenActive = true
            return (n, .show, false)
        case .background(let t):
            if n.backgroundedAt == nil { n.backgroundedAt = t }
            n.promptWhenActive = true
            return (n, .show, false)
        case .inactive:
            // Cover the poems while the app switcher (or Control Center) is up; not while Face ID is asking.
            return (n, authenticating ? .keep : .show, false)
        case .active(let t):
            if authenticating { return (n, .keep, false) }
            if !n.locked, AppLock.shouldLock(backgroundedAt: n.backgroundedAt, now: t, after: lockAfter) { n.locked = true }
            n.backgroundedAt = nil
            guard n.locked else {
                n.promptWhenActive = false
                return (n, .hide, false)
            }
            let prompt = n.promptWhenActive
            n.promptWhenActive = false
            return (n, .show, prompt)
        }
    }
}

enum LockEvent: Equatable {
    case launched
    case background(Date)
    case inactive
    case active(Date)
}

/// What shows while Lineation is locked: the name, a word button, and no poems.
struct LockView: View {
    @EnvironmentObject private var lock: AppLock

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Text("Lineation")
                .font(.poem(.largeTitle, weight: 500))
                .foregroundStyle(Color.lnText)
            if lock.locked {
                Text("Your poems are locked.")
                    .foregroundStyle(Color.lnSecondary)
                Button("Unlock with \(lock.methodName)") { Task { await lock.unlock() } }
                    .buttonStyle(PrimaryButtonStyle())
                    .frame(maxWidth: 320)
                    .accessibilityIdentifier("unlockButton")
            }
            if let m = lock.message {
                Text(m).font(.footnote).foregroundStyle(Color.lnSecondary).multilineTextAlignment(.center)
            }
            Spacer()
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.lnGround.ignoresSafeArea())
    }
}
