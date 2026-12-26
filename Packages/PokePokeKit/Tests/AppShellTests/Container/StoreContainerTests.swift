import Foundation
import Navigation
import ShopDomain
import TestSupport
import Testing
import Types

@testable import AppShell

private let pending = PendingPayment(
    userId: "u1", paymentId: "p1", productId: "credit_100", checkoutURL: URL(fileURLWithPath: "/pay/x"))

private let succeeded = Payment(
    id: "p1", productId: "credit_100", amountVnd: 10000, status: .succeeded, creditBalance: 120)

@Suite("Container store (api.md §19)")
@MainActor struct ContainerStoreTests {
    private func flags(_ topup: Bool) -> FakeFeatureFlagsRepository {
        FakeFeatureFlagsRepository(cached: ["topup": topup, "credit_balance": true])
    }

    @Test("Me shows the entries only when signed in and the flag is on")
    func entries() throws {
        #expect(!(try makeContainer(onboarded: true, loggedIn: true, featureFlags: flags(false)).profile.showsStore))
        #expect(!(try makeContainer(onboarded: true, loggedIn: false, featureFlags: flags(true)).profile.showsStore))
        let container = try makeContainer(onboarded: true, loggedIn: true, featureFlags: flags(true))
        #expect(container.profile.showsStore)
        container.router.selectedTab = .me
        container.profile.openStore()
        #expect(container.router.mePath == [.store])
    }

    @Test("launch asks about the saved payment even with the flag off, and Me / quiz / chat get the balance")
    func launch() async throws {
        let repository = FakeStoreRepository(pending: pending)
        repository.enqueuePayment(.success(succeeded))
        let container = try makeContainer(
            onboarded: true, loggedIn: true, featureFlags: flags(false), payments: repository)
        #expect(container.profile.hasPendingPayment)
        await container.lifecycle.start()
        #expect(repository.asked.first == "p1")
        #expect(container.credit.balance == 120)
        #expect(!container.profile.hasPendingPayment)
    }

    @Test("logout forgets the payment and leaves the store and history screens")
    func logout() async throws {
        let repository = FakeStoreRepository(pending: pending)
        let container = try makeContainer(
            onboarded: true, loggedIn: true, featureFlags: flags(true), payments: repository)
        container.router.show(.store, in: .me)
        container.router.show(.transactions, in: .home)
        await container.session.logout()
        #expect(repository.savedPendingPayment() == nil)
        #expect(container.payments.pending == nil)
        #expect(container.router.mePath.isEmpty)
        #expect(container.router.homePath.isEmpty)
    }

    @Test("switching the flag off on the store screen leaves it; history stays readable")
    func flagOff() throws {
        let container = try makeContainer(onboarded: true, loggedIn: true, featureFlags: flags(true))
        container.router.selectedTab = .me
        container.router.push(.store)
        container.featureFlags.setOverride(false, for: .topup)
        #expect(container.router.mePath.isEmpty)
        #expect(container.router.isFeaturePausedPresented)
        container.router.show(.transactions, in: .me)
        #expect(container.router.mePath == [.transactions])
    }

    @Test("store deeplink opens the screen, or says it is paused")
    func deeplink() throws {
        let url = try #require(URL(string: "pokepoke-dev://store"))
        let on = try makeContainer(onboarded: true, loggedIn: true, featureFlags: flags(true))
        on.links.open(url)
        #expect(on.router.selectedTab == .me)
        #expect(on.router.mePath == [.store])
        let off = try makeContainer(onboarded: true, loggedIn: true, featureFlags: flags(false))
        off.links.open(url)
        #expect(off.router.mePath.isEmpty)
        #expect(off.router.isFeaturePausedPresented)
    }
}
