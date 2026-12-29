import CreditDomain
import Foundation
import PaymentDomain
import TestSupport
import Testing
import Types

@testable import FeaturePayment

private let page = URL(fileURLWithPath: "/pay/x")

private func payment(_ product: String = "credit_300", _ status: PaymentStatus = .succeeded, balance: Int? = 420)
    -> Payment
{
    Payment(id: "p1", productId: product, amountVnd: 25000, status: status, creditBalance: balance)
}

@MainActor private final class Screen {
    var isFree = true
    var canStay = true
}

@MainActor private struct Setup {
    let repository = FakePaymentRepository()
    let screen = Screen()
    let sleeper = ManualSleeper()
    let store: PaymentStore
    let presenter: PaymentAlertPresenter

    init() {
        let screen = screen
        let sleeper = sleeper
        let polling = ManualSleeper()  // vòng hỏi thanh toán không chạy trong test này
        store = PaymentStore(
            repository: repository, credit: CreditStore(repository: FakeCreditRepository(), userId: { "u1" }),
            userId: { "u1" }, sleep: { try await polling.sleep($0) })
        presenter = PaymentAlertPresenter(
            payments: store, canPresent: { screen.isFree }, canStay: { screen.canStay },
            sleep: { try await sleeper.sleep($0) })
    }

    func until(_ condition: () -> Bool) async {
        for _ in 0..<2000 where !condition() { try? await Task.sleep(for: .milliseconds(1)) }
        #expect(condition())
    }

    /// Một nhịp của `present()`.
    func tick() async {
        await until { sleeper.isWaiting }
        sleeper.tick()
        try? await Task.sleep(for: .milliseconds(10))
    }

    func succeed() async {
        repository.enqueueCheckout(.success(PaymentCheckout(payment: payment(), url: page)))
        await store.purchase(productId: "credit_300", credits: 300)
    }
}

@Suite("Payment alerts")
@MainActor struct PaymentAlertTests {
    @Test("waits until nothing covers the screen, never earlier than one beat")
    func gating() async {
        let test = Setup()
        await test.succeed()
        test.screen.isFree = false
        let presenting = Task { await test.presenter.present() }
        await test.tick()
        await test.tick()
        #expect(test.presenter.current == nil)
        test.screen.isFree = true
        #expect(test.presenter.current == nil)
        await test.tick()
        await presenting.value
        #expect(test.presenter.current == test.presenter.next)
        #expect(test.presenter.current != nil)
    }

    @Test("an alert removed without a button comes back; OK tells it once")
    func once() async {
        let test = Setup()
        await test.succeed()
        var presenting = Task { await test.presenter.present() }
        await test.tick()
        await presenting.value
        test.presenter.hidden()  // SwiftUI gỡ alert
        #expect(test.presenter.current == nil)
        presenting = Task { await test.presenter.present() }
        await test.tick()
        await presenting.value
        #expect(test.presenter.current != nil)
        test.presenter.acknowledge()
        #expect(test.presenter.next == nil)
        #expect(test.presenter.current == nil)
    }

    @Test("leaves when it may not stay, and after sign-out")
    func withdrawn() async {
        let test = Setup()
        await test.succeed()
        let presenting = Task { await test.presenter.present() }
        await test.tick()
        await presenting.value
        test.screen.canStay = false
        #expect(test.presenter.current == nil)
        test.screen.canStay = true
        test.store.userChanged()
        #expect(test.presenter.current == nil)
        #expect(test.presenter.next == nil)
    }

    @Test("success goes before a purchase error")
    func priority() async {
        let test = Setup()
        await test.succeed()
        test.repository.enqueueCheckout(.failure(.noConnection))
        await test.store.purchase(productId: "credit_100", credits: 100)
        guard case .success = test.presenter.next else { return #expect(Bool(false), "success first") }
        test.presenter.acknowledge()
        guard case .failure = test.presenter.next else { return #expect(Bool(false), "then the error") }
    }

    @Test("retry from the alert reuses the requestId, also if the alert already closed; cancel drops it")
    func retry() async {
        let test = Setup()
        test.repository.enqueueCheckout(.failure(.noConnection))
        await test.store.purchase(productId: "credit_300", credits: 300)
        guard case .failure(let failure) = test.presenter.next else { return #expect(Bool(false), "an error") }
        test.presenter.hidden()
        await test.presenter.retry(failure)
        #expect(test.repository.created.count == 2)
        #expect(test.repository.created[0] == test.repository.created[1])
        test.presenter.cancel()
        #expect(test.presenter.next == nil)
    }

    @Test(
        "nothing to tell for a payment that did not succeed",
        arguments: [PaymentStatus.pending, .canceled, .expired])
    func nothing(status: PaymentStatus) async {
        let test = Setup()
        test.repository.enqueueCheckout(
            .success(PaymentCheckout(payment: payment("credit_300", status), url: page)))
        await test.store.purchase(productId: "credit_300")
        test.store.checkout = nil
        test.repository.enqueuePayment(.success(payment("credit_300", status)))
        await test.store.pageClosed()
        #expect(test.presenter.next == nil)
    }

    @Test("message for a credit pack, a plan, and unknown amounts")
    func messages() {
        func text(_ product: String, credits: Int?, balance: Int?, _ language: String) -> String? {
            paymentSuccessMessage(
                PaymentSuccess(payment: payment(product, balance: balance), credits: credits), language: language)
        }
        #expect(text("credit_300", credits: 300, balance: 420, "en") == "300 credits added. New balance: 420.")
        #expect(text("credit_300", credits: 300, balance: 420, "vi") == "Đã cộng 300 credit. Số dư mới: 420.")
        #expect(text("credit_300", credits: nil, balance: 420, "en") == "New balance: 420.")
        #expect(text("credit_300", credits: 300, balance: nil, "vi") == "Đã cộng 300 credit.")
        #expect(text("credit_300", credits: nil, balance: nil, "en") == nil)
        #expect(text("yearly", credits: nil, balance: nil, "en") == "You are now on the Yearly plan.")
        #expect(text("yearly", credits: nil, balance: nil, "vi") == "Bạn đang dùng gói Năm.")
        #expect(text("monthly", credits: nil, balance: nil, "en") == "You are now on the Monthly plan.")
        #expect(text("monthly", credits: nil, balance: nil, "vi") == "Bạn đang dùng gói Tháng.")
    }
}
