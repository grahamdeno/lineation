import Foundation
import StoreKit

/// The one-time unlock: four more papers (Letterpress, Night, Sea, Blush) and three typefaces (Caslon, Typewriter,
/// Sans). Writing, versions, export, full resolution, PDF and text, and the Plum and Plain papers are always free.
@MainActor
final class UnlockStore: ObservableObject {
    /// Approved by Graham on 2026-12-03: $5.99, one-time, Family Sharing on. Product IDs are permanent.
    static let productID = "com.grahamdeno.lineation.unlock"

    @Published private(set) var purchased = false
    /// Debug builds unlock everything. Release builds, including TestFlight, need the purchase.
    @Published private(set) var isTestBuild = false
    @Published private(set) var product: Product?
    @Published var message: String?
    @Published private(set) var busy = false

    var isUnlocked: Bool { purchased || isTestBuild }

    private var updates: Task<Void, Never>?

    init() {
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let t) = result { await t.finish() }
                await self?.refreshEntitlement()
            }
        }
        Task { await refresh() }
    }

    deinit { updates?.cancel() }

    func refresh() async {
        isTestBuild = await Self.detectTestBuild()
        product = try? await Product.products(for: [Self.productID]).first
        await refreshEntitlement()
    }

    func refreshEntitlement() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, t.productID == Self.productID, t.revocationDate == nil {
                owned = true
            }
        }
        purchased = owned
    }

    func buy() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        // The product may not have loaded at launch (a slow or missing connection): ask once more before failing.
        if product == nil { product = try? await Product.products(for: [Self.productID]).first }
        guard let product else {
            message = "The App Store can’t be reached right now. Plum and Plain work in every format."
            return
        }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                if case .verified(let t) = verification {
                    await t.finish()
                    await refreshEntitlement()
                } else {
                    message = "The App Store couldn’t confirm the purchase."
                }
            case .pending:
                // Ask to Buy, or a payment that needs another step: say so instead of looking like nothing happened.
                message = "Waiting for approval. The papers unlock as soon as the purchase is approved."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch StoreKitError.userCancelled {
            // Cancelling is the writer's choice, not an error, however StoreKit reports it.
        } catch {
            message = "The purchase didn’t go through. You weren’t charged."
        }
    }

    func restore() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        var reached = true
        do {
            try await AppStore.sync()
        } catch StoreKitError.userCancelled {
            // Cancelling Apple's sign-in isn't an answer about earlier purchases: say nothing.
            return
        } catch {
            // Offline or another store error: what's already on this iPhone still counts, but don't claim
            // there was no purchase when the App Store wasn't reached.
            reached = false
        }
        await refreshEntitlement()
        message = purchased ? "Your unlock is restored."
            : reached ? "No earlier purchase was found for this Apple Account."
            : "Couldn\u{2019}t reach the App Store. Check your connection and try again."
    }

    /// Only builds made on a development machine unlock everything. TestFlight and App Review both run in
    /// Apple's sandbox, so a sandbox check would give the styles away to reviewers; testers use a free sandbox purchase.
    static func detectTestBuild() async -> Bool {
        #if DEBUG
        // The audit walk passes "-LNForceLocked YES" to see what a person who hasn't bought the unlock sees.
        return !UserDefaults.standard.bool(forKey: "LNForceLocked")
        #else
        return false
        #endif
    }
}
