import FeatureProfile
import FlagDomain
import Foundation
import Navigation
import PaymentDomain
import TestSupport
import Testing
import Types

@testable import AppShell

private let pending = PendingPayment(
    userId: "u1", paymentId: "p1", productId: "credit_100", checkoutURL: URL(fileURLWithPath: "/pay/x"))

private let succeeded = Payment(
    id: "p1", productId: "credit_100", amountVnd: 10000, status: .succeeded, creditBalance: 120)

@Suite("Container payments (api.md §19)")
@MainActor struct ContainerPaymentTests {
    private func flags(_ topup: Bool) -> FakeFeatureFlagsRepository {
        FakeFeatureFlagsRepository(cached: ["topup": topup, "credit_balance": true])
    }

    @Test("Me shows the payment rows only when signed in and a flag is on")
    func entries() throws {
        #expect(!(try makeContainer(onboarded: true, loggedIn: true, featureFlags: flags(false)).profile.showsPayments))
        #expect(!(try makeContainer(onboarded: true, loggedIn: false, featureFlags: flags(true)).profile.showsPayments))
        let container = try makeContainer(onboarded: true, loggedIn: true, featureFlags: flags(true))
        #expect(container.profile.showsPayments)
        container.router.selectedTab = .me
        container.profile.openTransactions()
        #expect(container.router.mePath == [.transactions])
    }

    @Test("launch asks about the saved payment even with the flag off, and Me / quiz / chat get the balance")
    func launch() async throws {
        let repository = FakePaymentRepository(pending: pending)
        repository.enqueuePayment(.success(succeeded))
        let container = try makeContainer(
            onboarded: true, loggedIn: true, featureFlags: flags(false), payments: repository)
        #expect(container.profile.hasPendingTopUp)
        #expect(!container.profile.hasPendingPlan)
        await container.lifecycle.start()
        #expect(repository.asked.first == "p1")
        #expect(container.credit.balance == 120)
        #expect(!container.profile.hasPendingTopUp)
    }

    @Test("logout forgets the payment and leaves the Credit and history screens")
    func logout() async throws {
        let repository = FakePaymentRepository(pending: pending)
        let container = try makeContainer(
            onboarded: true, loggedIn: true, featureFlags: flags(true), payments: repository)
        container.router.show(.credit, in: .me)
        container.router.show(.transactions, in: .home)
        await container.session.logout()
        #expect(repository.savedPendingPayment() == nil)
        #expect(container.payments.pending == nil)
        #expect(container.router.mePath.isEmpty)
        #expect(container.router.homePath.isEmpty)
    }

    @Test("switching both flags off on the Credit page leaves it; history stays readable")
    func flagOff() throws {
        let container = try makeContainer(onboarded: true, loggedIn: true, featureFlags: flags(true))
        container.router.selectedTab = .me
        container.router.push(.credit)
        container.featureFlags.setOverride(false, for: .topup)
        #expect(container.router.mePath == [.credit])
        container.featureFlags.setOverride(false, for: .creditBalance)
        #expect(container.router.mePath.isEmpty)
        #expect(container.router.isFeaturePausedPresented)
        container.router.show(.transactions, in: .me)
        #expect(container.router.mePath == [.transactions])
    }

    @Test(
        "the Me rows follow their flags; signed out shows nothing",
        arguments: [
            (true, true, true), (true, true, false), (true, false, true), (true, false, false),
            (false, true, true), (false, true, false), (false, false, true), (false, false, false),
        ])
    func meRows(balance: Bool, topup: Bool, subscription: Bool) throws {
        let repository = FakeFeatureFlagsRepository(
            cached: ["credit_balance": balance, "topup": topup, "subscription": subscription])
        let credit = FakeCreditRepository(saved: ("u1", 35))
        let profile = try makeContainer(onboarded: true, loggedIn: true, featureFlags: repository, credit: credit).profile
        #expect(profile.showsCredit == (balance || topup))
        #expect(profile.creditBalance == (balance ? 35 : nil))
        #expect(profile.showsSubscription == subscription)
        #expect(profile.showsPayments == (topup || subscription))
        let signedOut = try makeContainer(onboarded: true, loggedIn: false, featureFlags: repository).profile
        #expect(!signedOut.showsCredit && !signedOut.showsSubscription && !signedOut.showsPayments)
    }

    @Test("the plan name appears once the app has read the subscription, without a request from Me")
    func planName() throws {
        let container = try makeContainer(onboarded: true, loggedIn: true, featureFlags: flags(true))
        #expect(container.profile.planName == nil)
        container.payments.planLoaded(
            Subscription(
                planId: SubscriptionPlan.monthly, status: .active, currentPeriodStart: .distantPast,
                currentPeriodEnd: .distantFuture))
        #expect(container.profile.planName != nil)
        container.payments.planLoaded(
            Subscription(
                planId: SubscriptionPlan.monthly, status: .expired, currentPeriodStart: .distantPast,
                currentPeriodEnd: .distantPast))
        #expect(container.profile.planName == nil)
    }

    @Test("a pending plan is reminded on the subscription row, not on the Credit row")
    func pendingPlan() throws {
        let plan = PendingPayment(
            userId: "u1", paymentId: "p2", productId: SubscriptionPlan.yearly,
            checkoutURL: URL(fileURLWithPath: "/pay/y"))
        let profile = try makeContainer(
            onboarded: true, loggedIn: true, featureFlags: flags(true), payments: FakePaymentRepository(pending: plan)
        ).profile
        #expect(profile.hasPendingPlan)
        #expect(!profile.hasPendingTopUp)
    }

    @Test("closing the payment page leaves the user on the Credit page with the result")
    func backFromCheckout() async throws {
        let repository = FakePaymentRepository(pending: pending)
        repository.enqueuePayment(.success(succeeded))
        let container = try makeContainer(
            onboarded: true, loggedIn: true, featureFlags: flags(true), payments: repository)
        container.router.selectedTab = .me
        container.router.push(.credit)
        await container.payments.pageClosed()
        #expect(container.router.mePath == [.credit])
        #expect(container.payments.result?.status == .succeeded)
        #expect(container.credit.balance == 120)
    }

    @Test("subscription deeplink opens the screen, or says it is paused")
    func subscriptionDeeplink() throws {
        let url = try #require(URL(string: "pokepoke-dev://me/subscription"))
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
        container.router.explorePath = [.rewards, .credit, .subscription]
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
        container.router.push(.credit)
        container.router.push(.subscription)
        container.featureFlags.setOverride(false, for: .subscription)
        #expect(container.router.mePath == [.credit])
        #expect(container.router.isFeaturePausedPresented)
    }

    @Test("me/credit opens the Credit page, or says it is paused")
    func deeplink() throws {
        let url = try #require(URL(string: "pokepoke-dev://me/credit"))
        let on = try makeContainer(onboarded: true, loggedIn: true, featureFlags: flags(true))
        on.links.open(url)
        #expect(on.router.selectedTab == .me)
        #expect(on.router.mePath == [.credit])
        let off = try makeContainer(
            onboarded: true, loggedIn: true,
            featureFlags: FakeFeatureFlagsRepository(cached: ["subscription": true]))
        off.links.open(url)
        #expect(off.router.mePath.isEmpty)
        #expect(off.router.isFeaturePausedPresented)
    }
}
