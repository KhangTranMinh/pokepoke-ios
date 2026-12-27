import CreditDomain
import Foundation
import PaymentDomain
import Synchronization
import TestSupport
import Testing
import Types

private let pageURL = URL(fileURLWithPath: "/pay/abc")

private func payment(
    _ status: PaymentStatus, id: String = "p1", failure: PaymentFailure? = nil, balance: Int? = nil
) -> Payment {
    Payment(
        id: id, productId: "credit_300", amountVnd: 25000, status: status, lastFailure: failure, creditBalance: balance)
}

private func checkout(_ status: PaymentStatus = .pending, id: String = "p1") -> PaymentCheckout {
    PaymentCheckout(payment: payment(status, id: id), url: pageURL)
}

private let saved = PendingPayment(userId: "u1", paymentId: "p1", productId: "credit_300", checkoutURL: pageURL)

private nonisolated final class RequestIds: Sendable {
    private let next = Mutex(0)
    func make() -> String {
        next.withLock {
            $0 += 1
            return "req-\($0)"
        }
    }
}

@MainActor private final class User {
    var id: String? = "u1"
}

@MainActor private struct Setup {
    let repository: FakePaymentRepository
    let creditRepository = FakeCreditRepository()
    let user = User()
    let sleeper = ManualSleeper()
    let credit: CreditStore
    let store: PaymentStore

    init(pending: PendingPayment? = nil, userId: String? = "u1") {
        let repository = FakePaymentRepository(pending: pending)
        let user = user
        user.id = userId
        let credit = CreditStore(repository: creditRepository, userId: { user.id })
        let ids = RequestIds()
        let sleeper = sleeper
        self.repository = repository
        self.credit = credit
        store = PaymentStore(
            repository: repository, credit: credit, userId: { user.id }, makeRequestId: { ids.make() },
            sleep: { try await sleeper.sleep($0) })
    }

    func signOut() {
        user.id = nil
        credit.userChanged()
        store.userChanged()
    }

    /// Chờ điều kiện đúng (vòng hỏi chạy trong Task riêng).
    func until(_ condition: () -> Bool) async {
        for _ in 0..<2000 where !condition() { try? await Task.sleep(for: .milliseconds(1)) }
        #expect(condition())
    }

    /// Một lượt 3 giây: cho chạy rồi chờ lần hỏi tương ứng.
    func poll() async {
        await until { sleeper.isWaiting }
        let asked = repository.asked.count
        sleeper.tick()
        await until { repository.asked.count > asked && !store.isChecking }
    }

    func closePage() async {
        store.checkout = nil
        await store.pageClosed()
    }
}

@Suite("Payments (api.md §19.2)")
@MainActor struct PaymentStoreTests {
    @Test("buying saves the pending payment and opens the checkout page")
    func buy() async {
        let test = Setup()
        test.repository.enqueueCheckout(.success(checkout()))
        await test.store.purchase(productId: "credit_300")
        #expect(test.repository.created == [.init("req-1", "credit_300")])
        #expect(test.repository.savedPendingPayment() == saved)
        #expect(test.store.checkout == CheckoutPage(id: "p1", url: pageURL))
        #expect(test.store.buyingProductId == nil)
    }

    @Test("pressing buy twice quickly creates one payment, and nothing while the page is open")
    func doubleTap() async {
        let test = Setup()
        let gate = Gate()
        test.repository.enqueueCheckout(.success(checkout()), gate: gate)
        let first = Task { await test.store.purchase(productId: "credit_300") }
        await test.until { test.store.buyingProductId != nil }
        await test.store.purchase(productId: "credit_300")
        await test.store.purchase(productId: "credit_100")
        await gate.open()
        await first.value
        await test.store.purchase(productId: "credit_300")
        #expect(test.repository.created.count == 1)
    }

    @Test("retry after a network error reuses the requestId; a new press does not")
    func retry() async {
        let test = Setup()
        test.repository.enqueueCheckout(.failure(.noConnection))
        test.repository.enqueueCheckout(.failure(.noConnection))
        test.repository.enqueueCheckout(.success(checkout()))
        await test.store.purchase(productId: "credit_300")
        #expect(test.store.purchaseFailure?.error == .noConnection)
        #expect(test.store.checkout == nil)
        await test.store.retryPurchase()
        #expect(test.store.purchaseFailure != nil)
        await test.store.retryPurchase()
        #expect(test.repository.created.map(\.requestId) == ["req-1", "req-1", "req-1"])
        #expect(test.store.purchaseFailure == nil)
        #expect(test.store.checkout != nil)

        await test.closePage()
        await test.store.purchase(productId: "credit_300")
        #expect(test.repository.created.last?.requestId == "req-2")
    }

    @Test("a replayed payment that already succeeded shows the result without opening the page")
    func replayed() async {
        let test = Setup()
        test.repository.enqueueCheckout(
            .success(PaymentCheckout(payment: payment(.succeeded, balance: 320), url: pageURL)))
        await test.store.purchase(productId: "credit_300")
        #expect(test.store.checkout == nil)
        #expect(test.store.result?.status == .succeeded)
        #expect(test.credit.balance == 320)
        #expect(test.repository.savedPendingPayment() == nil)
    }

    @Test("feature_disabled leaves no error of its own: the flag alert handles it")
    func featureDisabled() async {
        let test = Setup()
        test.repository.enqueueCheckout(.failure(.server(status: 403, code: "feature_disabled")))
        await test.store.purchase(productId: "credit_300")
        #expect(test.store.purchaseFailure == nil)
        #expect(test.store.buyingProductId == nil)
    }

    @Test("closing the page (Done or swipe) asks the server; pending keeps Continue")
    func closeAsks() async {
        let test = Setup()
        test.repository.enqueueCheckout(.success(checkout()))
        test.repository.enqueuePayment(.success(payment(.pending, failure: .cardDeclined)))
        await test.store.purchase(productId: "credit_300")
        await test.closePage()
        #expect(test.repository.asked == ["p1"])
        #expect(test.store.pending == saved)
        #expect(test.store.latest?.lastFailure == .cardDeclined)
        #expect(test.store.result == nil)
        #expect(!test.sleeper.isWaiting)  // pending: không hỏi tiếp
        test.store.openPage()
        #expect(test.store.checkout == CheckoutPage(id: "p1", url: pageURL))
    }

    @Test("polls every 3 seconds; pending with a failure is not final; a result closes the page and sets the balance")
    func polling() async {
        let test = Setup()
        test.repository.enqueueCheckout(.success(checkout()))
        test.repository.enqueuePayment(.success(payment(.pending, failure: .cardDeclined)))
        test.repository.enqueuePayment(.success(payment(.processing)))
        test.repository.enqueuePayment(.success(payment(.succeeded, balance: 320)))
        await test.store.purchase(productId: "credit_300")
        await test.poll()
        #expect(test.store.checkout != nil)
        await test.poll()
        #expect(test.store.latest?.status == .processing)
        await test.poll()
        #expect(test.store.checkout == nil)
        #expect(test.store.pending == nil)
        #expect(test.store.result?.status == .succeeded)
        #expect(test.credit.balance == 320)
        #expect(test.creditRepository.saved == 320)
        #expect(test.sleeper.durations.allSatisfy { $0 == .seconds(3) })
        await test.store.pageClosed()  // onDismiss của sheet tự đóng
        #expect(test.repository.asked.count == 3)
    }

    @Test(
        "canceled and expired are final and leave the balance alone",
        arguments: [PaymentStatus.canceled, .expired])
    func otherResults(status: PaymentStatus) async {
        let test = Setup(pending: saved)
        test.repository.enqueuePayment(.success(payment(status)))
        await test.store.refresh()
        #expect(test.store.result?.status == status)
        #expect(test.store.pending == nil)
        #expect(test.repository.savedPendingPayment() == nil)
        #expect(test.credit.balance == nil)
        #expect(test.creditRepository.balanceCalls == 0)
    }

    @Test("offline while polling keeps going and catches the result later")
    func offline() async {
        let test = Setup()
        test.repository.enqueueCheckout(.success(checkout()))
        test.repository.enqueuePayment(.failure(.noConnection))
        test.repository.enqueuePayment(.success(payment(.succeeded, balance: 320)))
        await test.store.purchase(productId: "credit_300")
        await test.poll()
        #expect(test.store.checkFailed)
        #expect(test.store.checkout != nil)
        await test.poll()
        #expect(test.store.result?.status == .succeeded)
        #expect(!test.store.checkFailed)
    }

    @Test("processing after closing: asks for 60 seconds then waits for the user, who can still refresh")
    func processingTimeout() async {
        let test = Setup(pending: saved)
        test.repository.enqueuePayment(.success(payment(.processing)))
        await test.store.refresh()
        #expect(!test.store.canPurchase)
        for _ in 0..<PaymentStore.maxClosedPolls { await test.poll() }
        await test.until { test.sleeper.isWaiting }
        test.sleeper.tick()
        try? await Task.sleep(for: .milliseconds(20))
        #expect(!test.sleeper.isWaiting)
        #expect(test.repository.asked.count == 1 + PaymentStore.maxClosedPolls)
        #expect(test.store.pending == saved)
        await test.store.refresh()
        #expect(test.repository.asked.count == 2 + PaymentStore.maxClosedPolls)
    }

    @Test("an answer sent before the page closed does not replace the newer one")
    func staleAnswer() async {
        let test = Setup()
        let gate = Gate()
        test.repository.enqueueCheckout(.success(checkout()))
        test.repository.enqueuePayment(.success(payment(.pending)), gate: gate)
        test.repository.enqueuePayment(.success(payment(.succeeded, balance: 320)))
        await test.store.purchase(productId: "credit_300")
        await test.until { test.sleeper.isWaiting }
        test.sleeper.tick()
        await test.until { test.repository.asked.count == 1 }
        await test.closePage()
        await gate.open()
        try? await Task.sleep(for: .milliseconds(20))
        #expect(test.store.result?.status == .succeeded)
        #expect(test.store.latest == nil)
        #expect(test.store.pending == nil)
    }

    @Test("a payment saved before the app was killed is restored and asked about")
    func restored() async {
        let test = Setup(pending: saved)
        #expect(test.store.pending == saved)
        test.repository.enqueuePayment(.success(payment(.succeeded, balance: 320)))
        await test.store.refresh()
        #expect(test.repository.asked == ["p1"])
        #expect(test.store.result?.status == .succeeded)
        #expect(test.credit.balance == 320)
    }

    @Test("another user never sees or asks about it")
    func otherUser() async {
        let test = Setup(pending: saved, userId: "u2")
        #expect(test.store.pending == nil)
        await test.store.refresh()
        #expect(test.repository.asked.isEmpty)
    }

    @Test("signing out drops it, including an answer still on the way")
    func signOut() async {
        let test = Setup(pending: saved)
        let gate = Gate()
        test.repository.enqueuePayment(.success(payment(.succeeded, balance: 320)), gate: gate)
        let checking = Task { await test.store.refresh() }
        await test.until { test.repository.asked.count == 1 }
        test.signOut()
        await gate.open()
        await checking.value
        #expect(test.store.pending == nil)
        #expect(test.store.result == nil)
        #expect(test.credit.balance == nil)
        #expect(test.repository.savedPendingPayment() == nil)
    }

    @Test("signing out while the payment is being created opens nothing and saves nothing")
    func signOutWhileBuying() async {
        let test = Setup()
        let gate = Gate()
        test.repository.enqueueCheckout(.success(checkout()), gate: gate)
        let buying = Task { await test.store.purchase(productId: "credit_300") }
        await test.until { test.repository.created.count == 1 }
        test.signOut()
        await gate.open()
        await buying.value
        #expect(test.store.checkout == nil)
        #expect(test.repository.savedPendingPayment() == nil)
    }

    @Test("a payment the server no longer has is forgotten")
    func gone() async {
        let test = Setup(pending: saved)
        test.repository.enqueuePayment(.failure(.notFound))
        await test.store.refresh()
        #expect(test.store.pending == nil)
        #expect(test.repository.savedPendingPayment() == nil)
    }
}
