import Foundation
import StoreKit

/// The one-time unlock for the Letterpress and Night styles and full-resolution images.
/// Writing, versions, export and the Plain style are always free.
@MainActor
final class UnlockStore: ObservableObject {
    /// Proposed Product ID. Product IDs are permanent: Graham approves it before Grok creates it.
    static let productID = "com.grahamdeno.lineation.unlock"

    @Published private(set) var purchased = false
    /// TestFlight and debug builds unlock everything so the styles can be tested before the purchase exists.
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
        guard let product else {
            message = "The unlock isn't available yet. Plain works in every format."
            return
        }
        busy = true
        defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                if case .verified(let t) = verification {
                    await t.finish()
                    await refreshEntitlement()
                } else {
                    message = "The App Store couldn't confirm the purchase."
                }
            case .userCancelled, .pending:
                break
            @unknown default:
                break
            }
        } catch {
            message = "The purchase didn't go through. You weren't charged."
        }
    }

    func restore() async {
        busy = true
        defer { busy = false }
        try? await AppStore.sync()
        await refreshEntitlement()
        message = purchased ? "Your unlock is restored." : "No earlier purchase was found for this Apple Account."
    }

    static func detectTestBuild() async -> Bool {
        #if DEBUG
        return true
        #else
        guard let result = try? await AppTransaction.shared else { return false }
        switch result {
        case .verified(let t), .unverified(let t, _):
            return t.environment == .sandbox || t.environment == .xcode
        }
        #endif
    }
}
