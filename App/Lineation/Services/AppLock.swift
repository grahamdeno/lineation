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
    private var backgroundedAt: Date?
    private var authenticating = false
    private var window: UIWindow?

    /// Whether this iPhone can lock at all (it needs a passcode set).
    var canLock: Bool { LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) }

    /// "Face ID", "Touch ID" or "Passcode", for the words on screen.
    var methodName: String {
        let c = LAContext()
        _ = c.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch c.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        default: return "Passcode"
        }
    }

    /// True when the app should ask again: always at first open, otherwise after being away long enough.
    nonisolated static func shouldLock(backgroundedAt: Date?, now: Date, after: Double) -> Bool {
        guard let backgroundedAt else { return true }
        return now.timeIntervalSince(backgroundedAt) >= after
    }

    // MARK: Turning it on and off

    /// Turning the lock on asks once, so the writer knows it works before relying on it.
    func setEnabled(_ on: Bool) async {
        message = nil
        guard on else { enabled = false; return }
        guard canLock else {
            message = "Set a passcode for this iPhone in Settings first; the lock needs one."
            return
        }
        if await evaluate(reason: "Turn on the lock for your poems") { enabled = true }
    }

    // MARK: The app's life

    private var didLaunch = false

    func launched() {
        guard enabled, !didLaunch else { return }
        didLaunch = true
        locked = true
        showCover()
    }

    func phaseChanged(to phase: ScenePhase) {
        guard enabled, !authenticating else { return }
        switch phase {
        case .background:
            backgroundedAt = .now
            // Cover the poems now, so the app switcher's picture shows none.
            showCover()
        case .active:
            if locked || Self.shouldLock(backgroundedAt: backgroundedAt, now: .now, after: lockAfter) {
                locked = true
                showCover()
                Task { await unlock() }
            } else {
                hideCover()
            }
        default:
            break
        }
    }

    func unlock() async {
        guard locked, !authenticating else { return }
        if await evaluate(reason: "Unlock your poems") {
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
            message = (error as? LAError)?.code == .userCancel || (error as? LAError)?.code == .appCancel
                ? nil : "That didn\u{2019}t work. Try again."
            return false
        }
    }

    // MARK: The cover window

    private func showCover() {
        if let window { window.isHidden = false; return }
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState != .unattached }) else { return }
        let w = UIWindow(windowScene: scene)
        w.windowLevel = .alert + 1
        w.rootViewController = UIHostingController(rootView: LockView().environmentObject(self))
        w.makeKeyAndVisible()
        window = w
    }

    private func hideCover() {
        window?.isHidden = true
        window = nil
    }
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
            Text("Your poems are locked.")
                .foregroundStyle(Color.lnSecondary)
            if lock.locked {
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
