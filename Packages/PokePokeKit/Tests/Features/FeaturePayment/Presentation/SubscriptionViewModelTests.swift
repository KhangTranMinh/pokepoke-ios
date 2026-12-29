import AuthDomain
import CreditDomain
import FavouriteDomain
import Foundation
import PaymentDomain
import TestSupport
import Testing
import Types

@testable import FeaturePayment

private nonisolated let now = Date(timeIntervalSince1970: 1_800_000_000)

private let catalog = PaymentCatalog(
    creditPacks: [],
    plans: [SubscriptionPlan(id: "monthly", priceVnd: 99000), SubscriptionPlan(id: "yearly", priceVnd: 990000)],
    benefits: [PlanBenefit(key: .appIcons, platforms: ["ios"], free: 0, monthly: 2, yearly: -1)])

private func subscription(
    _ status: Subscription.Status, plan: String = "monthly", end: Date = now.addingTimeInterval(180),
    grace: Date? = nil, testMode: Bool = false
) -> Subscription {
    Subscription(
        planId: plan, status: status, currentPeriodStart: now, currentPeriodEnd: end, graceEndsAt: grace,
        testMode: testMode)
}

private func payment(_ status: PaymentStatus) -> Payment {
    Payment(id: "p1", productId: "monthly", amountVnd: 99000, status: status)
}

@MainActor private struct Setup {
    let repository = FakePaymentRepository()
    let session: SessionStore
    let sleeper = ManualSleeper()
    let payments: PaymentStore
    let viewModel: SubscriptionViewModel
    let planChanges = CallCounter()

    init() {
        let session = SessionStore(
            auth: FakeAuthRepository(session: Fixtures.session(), token: "t"),
            favourites: FavouritesStore(repository: FakeFavouritesRepository()))
        self.session = session
        let sleeper = sleeper
        let closedPage = ManualSleeper()  // vòng hỏi thanh toán không chạy trong test này
        payments = PaymentStore(
            repository: repository,
            credit: CreditStore(repository: FakeCreditRepository(), userId: { session.session?.userId }),
            userId: { session.session?.userId }, sleep: { try await closedPage.sleep($0) })
        let counter = planChanges
        viewModel = SubscriptionViewModel(
            repository: repository, payments: payments, session: session, planChanged: { counter.increment() },
            now: { now },
            sleep: { try await sleeper.sleep($0) })
        repository.enqueueCatalog(.success(catalog))
    }

    func until(_ condition: () -> Bool) async {
        for _ in 0..<2000 where !condition() { try? await Task.sleep(for: .milliseconds(1)) }
        #expect(condition())
    }
}

@Suite("Subscription screen (api.md §19.3)")
@MainActor struct SubscriptionViewModelTests {
    @Test(
        "loads plans, benefits and each of the four states",
        arguments: [
            Subscription.Status.active, .canceled, .pastDue, .expired,
        ])
    func load(status: Subscription.Status) async {
        let test = Setup()
        test.repository.enqueueSubscription(.success(subscription(status)))
        #expect(test.viewModel.phase == .loading)
        await test.viewModel.start()
        #expect(test.viewModel.phase == .loaded)
        #expect(test.viewModel.subscription?.status == status)
        #expect(test.viewModel.plans == catalog.plans)
        #expect(test.viewModel.benefits == catalog.benefits)
    }

    @Test("failure, then retry; a later failure keeps what is on screen")
    func failure() async {
        let test = Setup()
        test.repository.enqueueSubscription(.failure(.noConnection))
        test.repository.enqueueSubscription(.success(nil))
        test.repository.enqueueSubscription(.failure(.noConnection))
        await test.viewModel.load()
        #expect(test.viewModel.phase == .failed(.noConnection))
        await test.viewModel.load()
        await test.viewModel.load()
        #expect(test.viewModel.phase == .loaded)
        #expect(test.viewModel.offers.map(\.action) == [.subscribe, .subscribe])
    }

    @Test("an active plan past its end is not treated as expired")
    func activeAfterEnd() async {
        let test = Setup()
        test.repository.enqueueSubscription(.success(subscription(.active, end: now.addingTimeInterval(-5))))
        await test.viewModel.load()
        #expect(test.viewModel.subscription?.status == .active)
        #expect(test.viewModel.offers.map(\.action) == [.none, .upgrade])
    }

    @Test("cancel, resume and change plan take the server answer")
    func actions() async {
        let test = Setup()
        test.repository.enqueueSubscription(.success(subscription(.active, plan: "yearly")))
        test.repository.enqueueSubscription(.success(subscription(.canceled, plan: "yearly")))
        test.repository.enqueueSubscription(.success(subscription(.active, plan: "yearly")))
        test.repository.enqueueSubscription(.success(subscription(.active, plan: "yearly", testMode: true)))
        await test.viewModel.load()
        await test.viewModel.cancel()
        #expect(test.viewModel.subscription?.status == .canceled)
        await test.viewModel.resume()
        #expect(test.viewModel.subscription?.status == .active)
        await test.viewModel.changePlan(to: "monthly")
        #expect(test.viewModel.subscription?.testMode == true)
        #expect(test.repository.subscriptionCalls == ["get", "cancel", "resume", "change:monthly"])
        #expect(test.viewModel.error == nil)
    }

    @Test("every load and change tells the rest of the app to read the benefits again")
    func planChanged() async {
        let test = Setup()
        test.repository.enqueueSubscription(.success(subscription(.pastDue)))
        test.repository.enqueueSubscription(.success(subscription(.expired)))
        await test.viewModel.load()
        await test.viewModel.cancel()
        #expect(test.planChanges.value == 2)
    }

    @Test("cancel while past due expires at once")
    func cancelPastDue() async {
        let test = Setup()
        test.repository.enqueueSubscription(.success(subscription(.pastDue)))
        test.repository.enqueueSubscription(.success(subscription(.expired)))
        await test.viewModel.load()
        await test.viewModel.cancel()
        #expect(test.viewModel.subscription?.status == .expired)
    }

    @Test(
        "an action failure shows an error; 409 also reloads",
        arguments: [
            "no_active_subscription", "payment_required",
        ])
    func conflict(code: String) async {
        let test = Setup()
        test.repository.enqueueSubscription(.success(subscription(.canceled)))
        test.repository.enqueueSubscription(.failure(.server(status: 409, code: code)))
        test.repository.enqueueSubscription(.success(subscription(.expired)))
        await test.viewModel.load()
        await test.viewModel.resume()
        #expect(test.viewModel.error == .server(status: 409, code: code))
        #expect(test.viewModel.subscription?.status == .expired)
        #expect(!test.viewModel.isWorking)
    }

    @Test("a network failure keeps the plan and does not reload")
    func actionOffline() async {
        let test = Setup()
        test.repository.enqueueSubscription(.success(subscription(.active)))
        test.repository.enqueueSubscription(.failure(.noConnection))
        await test.viewModel.load()
        await test.viewModel.cancel()
        #expect(test.viewModel.error == .noConnection)
        #expect(test.viewModel.subscription?.status == .active)
        #expect(test.repository.subscriptionCalls == ["get", "cancel"])
    }

    @Test("a switched-off flag shows no error (the app leaves the screen)")
    func flagOff() async {
        let test = Setup()
        test.repository.enqueueSubscription(.success(subscription(.active, plan: "yearly")))
        test.repository.enqueueSubscription(.failure(.server(status: 403, code: "feature_disabled")))
        await test.viewModel.load()
        await test.viewModel.changePlan(to: "monthly")
        #expect(test.viewModel.error == nil)
    }

    @Test("buying goes through the payment store with the plan id")
    func subscribe() async {
        let test = Setup()
        test.repository.enqueueSubscription(.success(nil))
        test.repository.enqueueCheckout(
            .success(PaymentCheckout(payment: payment(.pending), url: URL(fileURLWithPath: "/pay/x"))))
        await test.viewModel.load()
        await test.viewModel.subscribe("monthly")
        #expect(test.repository.created.map(\.productId) == ["monthly"])
        #expect(test.payments.checkout?.id == "p1")
    }

    @Test("subscription_exists has its own failure, cannot be retried and reloads the plan")
    func alreadySubscribed() async throws {
        let test = Setup()
        test.repository.enqueueSubscription(.success(nil))
        test.repository.enqueueSubscription(.success(subscription(.active)))
        test.repository.enqueueCheckout(.failure(.server(status: 409, code: "subscription_exists")))
        await test.viewModel.load()
        await test.viewModel.subscribe("monthly")
        await test.viewModel.purchaseFailed()
        #expect(test.payments.purchaseFailure?.canRetry == false)
        #expect(test.viewModel.subscription?.status == .active)
        await test.payments.retryPurchase(try #require(test.payments.purchaseFailure))
        #expect(test.repository.created.count == 1)
        test.payments.dismissFailure()
        #expect(test.payments.purchaseFailure == nil)
    }

    @Test("retrying a lost request reuses the requestId")
    func retry() async throws {
        let test = Setup()
        test.repository.enqueueCheckout(.failure(.noConnection))
        await test.viewModel.subscribe("yearly")
        await test.payments.retryPurchase(try #require(test.payments.purchaseFailure))
        #expect(test.repository.created.count == 2)
        #expect(test.repository.created[0] == test.repository.created[1])
    }

    @Test("a canceled plan payment shows nothing but still reloads the plan")
    func canceledPayment() async {
        let test = Setup()
        test.repository.enqueueSubscription(.success(nil))
        test.repository.enqueueSubscription(.success(subscription(.active)))
        test.repository.enqueueCheckout(
            .success(PaymentCheckout(payment: payment(.pending), url: URL(fileURLWithPath: "/pay/x"))))
        test.repository.enqueuePayment(.success(payment(.canceled)))
        await test.viewModel.load()
        await test.viewModel.subscribe("monthly")
        test.payments.checkout = nil
        await test.payments.pageClosed()
        #expect(test.payments.result == nil)
        #expect(test.payments.finishedPlanPayments == 1)
        await test.viewModel.paymentFinished()
        #expect(test.viewModel.subscription?.status == .active)
    }

    @Test("reloads after the period ends, not sooner than ten seconds later")
    func deadline() async {
        let test = Setup()
        test.repository.enqueueSubscription(.success(subscription(.active, testMode: true)))
        test.repository.enqueueSubscription(.success(subscription(.active, end: now.addingTimeInterval(-5))))
        test.repository.enqueueSubscription(.success(subscription(.expired)))
        await test.viewModel.load()
        let follow = Task { await test.viewModel.followDeadline() }
        await test.until { test.sleeper.isWaiting }
        #expect(test.sleeper.durations == [.seconds(182)])
        test.sleeper.tick()
        await test.until { test.sleeper.durations.count == 2 }
        #expect(test.sleeper.durations.last == .seconds(10))
        await test.until { test.sleeper.isWaiting }
        test.sleeper.tick()
        await follow.value  // hết gói → không còn mốc nào
        #expect(test.viewModel.subscription?.status == .expired)
    }

    @Test("past due waits for the end of the grace period")
    func graceDeadline() {
        let grace = now.addingTimeInterval(60)
        #expect(subscription(.pastDue, grace: grace).nextDeadline == grace)
        #expect(subscription(.expired).nextDeadline == nil)
    }

    @Test("a late answer after the session is lost is dropped")
    func sessionLoss() async {
        let test = Setup()
        let gate = Gate()
        test.repository.enqueueSubscription(.success(subscription(.active)), gate: gate)
        let load = Task { await test.viewModel.load() }
        await test.until { !test.repository.subscriptionCalls.isEmpty }
        await test.session.logout()
        await gate.open()
        await load.value
        #expect(test.viewModel.subscription == nil)
        #expect(test.viewModel.plans.isEmpty)
    }
}
