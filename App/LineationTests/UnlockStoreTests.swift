import StoreKit
import StoreKitTest
import XCTest
@testable import Lineation

/// The unlock, bought against a local copy of the App Store (Lineation.storekit, matching App Store Connect).
/// No Apple Account, no network, no money. Every way a purchase can go, and what the writer sees.
final class UnlockStoreTests: XCTestCase {
    private var session: SKTestSession!

    override func setUpWithError() throws {
        // Debug builds unlock everything; this makes the store behave like the App Store build.
        UserDefaults.standard.set(true, forKey: "LNForceLocked")
        let url = try XCTUnwrap(Bundle(for: UnlockStoreTests.self).url(forResource: "Lineation", withExtension: "storekit"))
        session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
    }

    override func tearDownWithError() throws {
        session.clearTransactions()
        UserDefaults.standard.removeObject(forKey: "LNForceLocked")
    }

    @MainActor private func makeStore() async -> UnlockStore {
        let store = UnlockStore()
        await store.refresh()
        return store
    }

    /// Waits for something that arrives through Transaction.updates (approval, refund). The host app's own store
    /// listens too, so this also asks for the current entitlement rather than relying on the update alone.
    @MainActor private func eventually(_ what: String, store: UnlockStore? = nil, timeout: TimeInterval = 10,
                                       _ condition: () -> Bool) async {
        let end = Date().addingTimeInterval(timeout)
        while !condition() && Date() < end {
            try? await Task.sleep(nanoseconds: 200_000_000)
            await store?.refreshEntitlement()
        }
        XCTAssertTrue(condition(), what)
    }

    @MainActor func testTheProductMatchesAppStoreConnect() async throws {
        let store = await makeStore()
        let product = try XCTUnwrap(store.product, "the unlock loads from the store")
        XCTAssertEqual(product.id, "com.grahamdeno.lineation.unlock")
        XCTAssertEqual(product.type, .nonConsumable)
        XCTAssertEqual(product.displayName, "Papers and Typefaces")
        XCTAssertEqual(product.description, "Four more papers and three typefaces. Yours for good.")
        XCTAssertEqual(product.price, Decimal(string: "5.99"))
        XCTAssertTrue(product.isFamilyShareable)
        await eventually("nothing is unlocked before the purchase", store: store) {
            !store.isUnlocked
        }
    }

    @MainActor func testBuyingUnlocks() async {
        let store = await makeStore()
        await store.buy()
        XCTAssertTrue(store.purchased)
        XCTAssertTrue(store.isUnlocked)
        XCTAssertNil(store.message, "a purchase that went through needs no message")
        XCTAssertFalse(store.busy)
    }

    /// The simulator can't reproduce a real cancel: StoreKitTest turns a simulated cancel into a thrown error, not
    /// the .userCancelled result a real iPhone returns. So this checks only that nothing unlocks; "cancel shows no
    /// message" is a TestFlight check on the iPhone (PR checklist).
    @MainActor func testCancellingLeavesItLocked() async {
        session.failTransactionsEnabled = true
        session.failureError = .paymentCancelled
        let store = await makeStore()
        await store.buy()
        XCTAssertFalse(store.isUnlocked)
        XCTAssertFalse(store.busy)
        print("STORE|simulated cancel message: \(store.message ?? "none")")
    }

    @MainActor func testAFailedPurchaseSaysSoAndChargesNothing() async {
        session.failTransactionsEnabled = true
        session.failureError = .unknown
        let store = await makeStore()
        await store.buy()
        XCTAssertFalse(store.isUnlocked)
        XCTAssertEqual(store.message, "The purchase didn’t go through. You weren’t charged.")
        XCTAssertFalse(store.busy, "the buttons work again after a failure")
        XCTAssertFalse(session.allTransactions().contains { $0.state == .purchased }, "nothing was bought")
    }

    @MainActor func testAskToBuyWaitsThenUnlocksWhenApproved() async throws {
        session.askToBuyEnabled = true
        let store = await makeStore()
        await store.buy()
        XCTAssertFalse(store.isUnlocked, "nothing unlocks before approval")
        XCTAssertEqual(store.message, "Waiting for approval. The papers unlock as soon as the purchase is approved.")
        let pending = try XCTUnwrap(session.allTransactions().first(where: \.pendingAskToBuyConfirmation))
        try session.approveAskToBuyTransaction(identifier: pending.identifier)
        await eventually("the papers unlock once the purchase is approved", store: store) { store.isUnlocked }
    }

    @MainActor func testAskToBuyDeclinedStaysLocked() async throws {
        session.askToBuyEnabled = true
        let store = await makeStore()
        await store.buy()
        let pending = try XCTUnwrap(session.allTransactions().first(where: \.pendingAskToBuyConfirmation))
        try session.declineAskToBuyTransaction(identifier: pending.identifier)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        await store.refreshEntitlement()
        XCTAssertFalse(store.isUnlocked)
    }

    @MainActor func testRestoreBringsTheUnlockBack() async {
        let first = await makeStore()
        await first.buy()
        XCTAssertTrue(first.purchased)
        // A fresh store stands in for a reinstall or a second iPhone on the same Apple Account.
        let second = await makeStore()
        await second.restore()
        XCTAssertTrue(second.isUnlocked)
        XCTAssertEqual(second.message, "Your unlock is restored.")
    }

    @MainActor func testRestoreWithNoPurchaseSaysSo() async {
        let store = await makeStore()
        await store.restore()
        XCTAssertFalse(store.isUnlocked)
        XCTAssertEqual(store.message, "No earlier purchase was found for this Apple Account.")
    }

    @MainActor func testARefundLocksThePapersAgain() async throws {
        let store = await makeStore()
        await store.buy()
        XCTAssertTrue(store.isUnlocked)
        let bought = try XCTUnwrap(session.allTransactions().first)
        try session.refundTransaction(identifier: bought.identifier)
        await eventually("a refunded unlock locks the papers again", store: store) { !store.isUnlocked }
    }

    @MainActor func testTwoQuickTapsBuyOnce() async {
        let store = await makeStore()
        async let first: Void = store.buy()
        async let second: Void = store.buy()
        _ = await (first, second)
        XCTAssertTrue(store.isUnlocked)
        XCTAssertEqual(session.allTransactions().count, 1, "only one purchase went through")
    }
}
