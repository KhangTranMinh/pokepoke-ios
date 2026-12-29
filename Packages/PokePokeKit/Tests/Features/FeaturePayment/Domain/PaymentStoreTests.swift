import CreditDomain
import Foundation
import PaymentDomain
import Synchronization
import TestSupport
import Testing
import Types

private let pageURL = URL(fileURLWithPath: "/pay/abc")

private func payment(
    _ status: PaymentStatus, id: String = "p1", product: String = "credit_300", balance: Int? = nil
) -> Payment {
    Payment(id: id, productId: product, amountVnd: 25000, status: status, creditBalance: balance)
}

private func checkout(_ status: PaymentStatus = .pending, id: String = "p1") -> PaymentCheckout {
    PaymentCheckout(payment: payment(status, id: id), url: pageURL)
}

private let saved = PendingPayment(userId: "u1", paymentId: "p1")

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
        await until { repository.asked.count > asked && (sleeper.isWaiting || store.pending == nil) }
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
    func retry() async throws {
        let test = Setup()
        test.repository.enqueueCheckout(.failure(.noConnection))
        test.repository.enqueueCheckout(.failure(.noConnection))
        test.repository.enqueueCheckout(.success(checkout()))
        await test.store.purchase(productId: "credit_300")
        #expect(test.store.purchaseFailure?.error == .noConnection)
        #expect(test.store.checkout == nil)
        let failure = try #require(test.store.purchaseFailure)
        test.store.dismissFailure()  // alert đóng có thể xóa trước khi nút "Thử lại" chạy
        await test.store.retryPurchase(failure)
        #expect(test.store.purchaseFailure != nil)
        await test.store.retryPurchase(try #require(test.store.purchaseFailure))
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
        #expect(test.store.result?.payment.status == .succeeded)
        #expect(test.credit.balance == 320)
        test.store.dismissResult()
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

    @Test(
        "closing the page without a success shows nothing",
        arguments: [PaymentStatus.pending, .canceled, .expired])
    func closedWithoutPaying(status: PaymentStatus) async {
        let test = Setup()
        test.repository.enqueueCheckout(.success(checkout()))
        test.repository.enqueuePayment(.success(payment(status)))
        await test.store.purchase(productId: "credit_300")
        await test.closePage()
        #expect(test.repository.asked == ["p1"])
        #expect(test.store.result == nil)
        #expect(test.store.processing == nil)
        #expect(test.store.purchaseFailure == nil)
        #expect(test.store.canPurchase)
        // Còn chờ thì nhớ (để hỏi lại), đã kết thúc thì quên.
        #expect((test.repository.savedPendingPayment() != nil) == (status == .pending))
    }

    @Test("closing the page offline shows nothing, keeps the payment, and buying stays possible")
    func closedOffline() async {
        let test = Setup()
        test.repository.enqueueCheckout(.success(checkout()))
        test.repository.enqueuePayment(.failure(.noConnection))
        await test.store.purchase(productId: "credit_300")
        await test.closePage()
        #expect(test.store.result == nil)
        #expect(test.store.processing == nil)
        #expect(test.store.canPurchase)
        #expect(test.repository.savedPendingPayment() == saved)
    }

    @Test("pressing buy again sends a new request and opens the page it gets back")
    func buyAgain() async {
        let test = Setup(pending: saved)
        let other = URL(fileURLWithPath: "/pay/def")
        test.repository.enqueueCheckout(
            .success(PaymentCheckout(payment: payment(.pending, id: "p2", product: "credit_100"), url: other)))
        await test.store.purchase(productId: "credit_100")
        #expect(test.repository.created == [.init("req-1", "credit_100")])
        #expect(test.store.checkout == CheckoutPage(id: "p2", url: other))
        #expect(test.repository.savedPendingPayment() == PendingPayment(userId: "u1", paymentId: "p2"))
    }

    @Test("a buy answered with a payment in processing, of another product, opens its page")
    func buyWhileProcessing() async {
        let test = Setup()
        test.repository.enqueueCheckout(
            .success(PaymentCheckout(payment: payment(.processing, id: "p9", product: "yearly"), url: pageURL)))
        await test.store.purchase(productId: "credit_300")
        #expect(test.store.checkout == CheckoutPage(id: "p9", url: pageURL))
        #expect(test.store.processing?.isPlan == true)
    }

    @Test("an old payment that succeeded is still announced when buying again overtakes its check")
    func successOvertaken() async {
        let test = Setup(pending: saved)
        let gate = Gate()
        test.repository.enqueuePayment(.success(payment(.succeeded, balance: 320)), gate: gate)
        test.repository.enqueueCheckout(.success(checkout(id: "p2")))
        let checking = Task { await test.store.refresh() }
        await test.until { test.repository.asked.count == 1 }
        await test.store.purchase(productId: "credit_300")
        await gate.open()
        await checking.value
        #expect(test.store.result?.payment.id == "p1")
        #expect(test.repository.savedPendingPayment() == PendingPayment(userId: "u1", paymentId: "p2"))
        test.store.dismissResult()  // đã đọc kết quả cũ: bản lưu của thanh toán mới còn nguyên
        #expect(test.repository.savedPendingPayment() != nil)
    }

    @Test("polls every 3 seconds; pending is not final; a result closes the page and sets the balance")
    func polling() async {
        let test = Setup()
        test.repository.enqueueCheckout(.success(checkout()))
        test.repository.enqueuePayment(.success(payment(.pending)))
        test.repository.enqueuePayment(.success(payment(.processing)))
        test.repository.enqueuePayment(.success(payment(.succeeded, balance: 320)))
        await test.store.purchase(productId: "credit_300")
        await test.poll()
        #expect(test.store.checkout != nil)
        await test.poll()
        #expect(test.store.processing != nil)
        await test.poll()
        #expect(test.store.checkout == nil)
        #expect(test.store.pending == nil)
        #expect(test.store.result?.payment.status == .succeeded)
        #expect(test.credit.balance == 320)
        #expect(test.creditRepository.saved == 320)
        #expect(test.sleeper.durations.allSatisfy { $0 == .seconds(3) })
        await test.store.pageClosed()  // onDismiss của sheet tự đóng
        #expect(test.repository.asked.count == 3)
    }

    @Test("offline while polling keeps going and catches the result later")
    func offline() async {
        let test = Setup()
        test.repository.enqueueCheckout(.success(checkout()))
        test.repository.enqueuePayment(.failure(.noConnection))
        test.repository.enqueuePayment(.success(payment(.succeeded, balance: 320)))
        await test.store.purchase(productId: "credit_300")
        await test.poll()
        #expect(test.store.result == nil)
        #expect(test.store.checkout != nil)
        await test.poll()
        #expect(test.store.result?.payment.status == .succeeded)
    }

    @Test("processing: 3 seconds for 60 seconds, then slowly while the line is on screen, until it ends")
    func processingSlow() async {
        let test = Setup(pending: saved)
        let answers = Array(repeating: PaymentStatus.processing, count: PaymentStore.maxClosedPolls + 2) + [.pending]
        for status in answers { test.repository.enqueuePayment(.success(payment(status))) }
        await test.store.refresh()
        #expect(!test.store.canPurchase)
        for _ in 0..<PaymentStore.maxClosedPolls { await test.poll() }
        await test.until { test.sleeper.isWaiting }
        test.sleeper.tick()
        try? await Task.sleep(for: .milliseconds(20))
        #expect(!test.sleeper.isWaiting)  // vòng nhanh đã dừng; màn không hiện thì không hỏi
        #expect(test.repository.asked.count == 1 + PaymentStore.maxClosedPolls)

        let line = Task { await test.store.followProcessing() }
        await test.poll()
        #expect(test.sleeper.durations.last == PaymentStore.slowPollInterval)
        #expect(!test.store.canPurchase)
        await test.until { test.sleeper.isWaiting }
        test.sleeper.tick()
        await line.value  // server nói `pending`: dòng và khóa nút biến mất
        #expect(test.store.processing == nil)
        #expect(test.store.canPurchase)
        #expect(test.store.result == nil)
    }

    @Test("leaving the screen stops the slow asking")
    func processingLineGone() async {
        let test = Setup(pending: saved)
        test.repository.enqueuePayment(.success(payment(.processing)))
        await test.store.refresh()
        let line = Task { await test.store.followProcessing() }
        await test.until { test.sleeper.durations.contains(PaymentStore.slowPollInterval) }
        line.cancel()
        await line.value
        #expect(test.repository.asked.count == 1)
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
        #expect(test.store.result?.payment.status == .succeeded)
        #expect(test.store.processing == nil)
        #expect(test.store.pending == nil)
    }

    @Test("a payment saved before the app was killed is restored and asked about")
    func restored() async {
        let test = Setup(pending: saved)
        #expect(test.store.pending == saved)
        test.repository.enqueuePayment(.success(payment(.succeeded, balance: 320)))
        await test.store.refresh()
        #expect(test.repository.asked == ["p1"])
        #expect(test.store.result?.payment.status == .succeeded)
        #expect(test.credit.balance == 320)
    }

    @Test("the credits of the pack bought are kept with the pending payment, through a restart")
    func credits() async {
        let test = Setup()
        test.repository.enqueueCheckout(.success(checkout()))
        await test.store.purchase(productId: "credit_300", credits: 300)
        let kept = PendingPayment(userId: "u1", paymentId: "p1", credits: 300)
        #expect(test.repository.savedPendingPayment() == kept)

        let restarted = Setup(pending: kept)
        restarted.repository.enqueuePayment(.success(payment(.succeeded, balance: 420)))
        await restarted.store.refresh()
        #expect(restarted.store.result?.credits == 300)
        #expect(restarted.store.result?.payment.creditBalance == 420)
    }

    @Test("a payment of another product answered to a press does not take that pack's credits")
    func creditsOfAnother() async {
        let test = Setup()
        test.repository.enqueueCheckout(
            .success(PaymentCheckout(payment: payment(.processing, id: "p9", product: "credit_1000"), url: pageURL)))
        await test.store.purchase(productId: "credit_300", credits: 300)
        #expect(test.repository.savedPendingPayment() == PendingPayment(userId: "u1", paymentId: "p9"))
    }

    @Test("a success is told once: kept until read, through a new press and a restart")
    func toldOnce() async {
        let test = Setup(pending: saved)
        test.repository.enqueuePayment(.success(payment(.succeeded, balance: 320)))
        test.repository.enqueueCheckout(.success(checkout(id: "p2")))
        await test.store.refresh()
        // Chưa đọc: còn trong bản lưu để app bị tắt vẫn báo lại.
        #expect(test.repository.savedPendingPayment() == saved)
        await test.store.refresh()
        #expect(test.repository.asked == ["p1"])
        await test.store.purchase(productId: "credit_300")
        #expect(test.store.result?.payment.id == "p1")
        test.store.dismissResult()
        #expect(test.store.result == nil)
        await test.closePage()  // server trả lại đúng `p1` đã thành công: không báo lần hai
        #expect(test.store.result == nil)
    }

    @Test("a second success waits behind the first")
    func twoSuccesses() async {
        let test = Setup()
        test.repository.enqueueCheckout(.success(PaymentCheckout(payment: payment(.succeeded), url: pageURL)))
        test.repository.enqueueCheckout(.success(PaymentCheckout(payment: payment(.succeeded, id: "p2"), url: pageURL)))
        await test.store.purchase(productId: "credit_300")
        await test.store.purchase(productId: "credit_300")
        #expect(test.store.result?.payment.id == "p1")
        test.store.dismissResult()
        #expect(test.store.result?.payment.id == "p2")
        test.store.dismissResult()
        #expect(test.store.result == nil)
    }

    @Test("signing out drops a success not yet told")
    func signOutUntold() async {
        let test = Setup(pending: saved)
        test.repository.enqueuePayment(.success(payment(.succeeded)))
        await test.store.refresh()
        test.signOut()
        #expect(test.store.result == nil)
        #expect(test.repository.savedPendingPayment() == nil)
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
