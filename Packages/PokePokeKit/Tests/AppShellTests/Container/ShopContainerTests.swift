import FeatureProfile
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

@Suite("Container shop (api.md §19)")
@MainActor struct ContainerShopTests {
    private func flags(_ topup: Bool) -> FakeFeatureFlagsRepository {
        FakeFeatureFlagsRepository(cached: ["topup": topup, "credit_balance": true])
    }

    @Test("Me shows the entries only when signed in and the flag is on")
    func entries() throws {
        #expect(!(try makeContainer(onboarded: true, loggedIn: true, featureFlags: flags(false)).profile.showsShop))
        #expect(!(try makeContainer(onboarded: true, loggedIn: false, featureFlags: flags(true)).profile.showsShop))
        let container = try makeContainer(onboarded: true, loggedIn: true, featureFlags: flags(true))
        #expect(container.profile.showsShop)
        container.router.selectedTab = .me
        container.profile.openShop()
        #expect(container.router.mePath == [.shop])
    }

    @Test("launch asks about the saved payment even with the flag off, and Me / quiz / chat get the balance")
    func launch() async throws {
        let repository = FakeShopRepository(pending: pending)
        repository.enqueuePayment(.success(succeeded))
        let container = try makeContainer(
            onboarded: true, loggedIn: true, featureFlags: flags(false), payments: repository)
        #expect(container.profile.hasPendingPayment)
        await container.lifecycle.start()
        #expect(repository.asked.first == "p1")
        #expect(container.credit.balance == 120)
        #expect(!container.profile.hasPendingPayment)
    }

    @Test("logout forgets the payment and leaves the shop and history screens")
    func logout() async throws {
        let repository = FakeShopRepository(pending: pending)
        let container = try makeContainer(
            onboarded: true, loggedIn: true, featureFlags: flags(true), payments: repository)
        container.router.show(.shop, in: .me)
        container.router.show(.transactions, in: .home)
        await container.session.logout()
        #expect(repository.savedPendingPayment() == nil)
        #expect(container.payments.pending == nil)
        #expect(container.router.mePath.isEmpty)
        #expect(container.router.homePath.isEmpty)
    }

    @Test("switching the flag off on the shop screen leaves it; history stays readable")
    func flagOff() throws {
        let container = try makeContainer(onboarded: true, loggedIn: true, featureFlags: flags(true))
        container.router.selectedTab = .me
        container.router.push(.shop)
        container.featureFlags.setOverride(false, for: .topup)
        #expect(container.router.mePath.isEmpty)
        #expect(container.router.isFeaturePausedPresented)
        container.router.show(.transactions, in: .me)
        #expect(container.router.mePath == [.transactions])
    }

    @Test(
        "the Me row follows both flags; signed out shows nothing",
        arguments: [
            (true, true, ShopEntry.all), (true, false, .credits), (false, true, .subscription), (false, false, nil),
        ])
    func meRow(topup: Bool, subscription: Bool, entry: ShopEntry?) throws {
        let repository = FakeFeatureFlagsRepository(cached: ["topup": topup, "subscription": subscription])
        let container = try makeContainer(onboarded: true, loggedIn: true, featureFlags: repository)
        #expect(container.profile.shopEntry == entry)
        #expect(try makeContainer(onboarded: true, loggedIn: false, featureFlags: repository).profile.shopEntry == nil)
        guard entry != nil else { return }
        container.router.selectedTab = .me
        container.profile.openShop()
        #expect(container.router.mePath == [entry == .subscription ? .subscription : .shop])
    }

    @Test("subscription deeplink opens the screen, or says it is paused")
    func subscriptionDeeplink() throws {
        let url = try #require(URL(string: "pokepoke-dev://store/subscription"))
        let on = try makeContainer(
            onboarded: true, loggedIn: true,
            featureFlags: FakeFeatureFlagsRepository(cached: ["subscription": true]))
        on.links.open(url)
        #expect(on.router.selectedTab == .me)
        #expect(on.router.mePath == [.subscription])
        let off = try makeContainer(onboarded: true, loggedIn: true, featureFlags: flags(true))
        off.links.open(url)
        #expect(off.router.mePath.isEmpty)
        #expect(off.router.isFeaturePausedPresented)
    }

    @Test("losing the session leaves the subscription screen, also on top of the rewards page")
    func subscriptionSessionLoss() async throws {
        let container = try makeContainer(
            onboarded: true, loggedIn: true,
            featureFlags: FakeFeatureFlagsRepository(cached: ["subscription": true, "topup": true, "rewards": true]))
        container.router.selectedTab = .explore
        container.router.explorePath = [.rewards, .shop, .subscription]
        container.router.mePath = [.subscription]
        await container.session.logout()
        #expect(container.router.explorePath.isEmpty)
        #expect(container.router.mePath.isEmpty)
    }

    @Test("switching the subscription flag off leaves its screen only")
    func subscriptionFlagOff() throws {
        let container = try makeContainer(
            onboarded: true, loggedIn: true,
            featureFlags: FakeFeatureFlagsRepository(cached: ["subscription": true, "topup": true]))
        container.router.selectedTab = .me
        container.router.push(.shop)
        container.router.push(.subscription)
        container.featureFlags.setOverride(false, for: .subscription)
        #expect(container.router.mePath == [.shop])
        #expect(container.router.isFeaturePausedPresented)
    }

    @Test("shop deeplink opens the screen, or says it is paused")
    func deeplink() throws {
        let url = try #require(URL(string: "pokepoke-dev://store"))
        let on = try makeContainer(onboarded: true, loggedIn: true, featureFlags: flags(true))
        on.links.open(url)
        #expect(on.router.selectedTab == .me)
        #expect(on.router.mePath == [.shop])
        let off = try makeContainer(onboarded: true, loggedIn: true, featureFlags: flags(false))
        off.links.open(url)
        #expect(off.router.mePath.isEmpty)
        #expect(off.router.isFeaturePausedPresented)
    }
}
