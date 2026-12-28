import AuthDomain
import FavouriteDomain
import Foundation
import Localization
import PaymentDomain
import TestSupport
import Testing
import Types

@testable import FeaturePayment

@MainActor private func makeSession() -> SessionStore {
    SessionStore(
        auth: FakeAuthRepository(session: Fixtures.session(), token: "t"),
        favourites: FavouritesStore(repository: FakeFavouritesRepository()))
}

private func item(
    _ id: String, kind: TransactionKind = .topup, status: TransactionStatus = .succeeded, credits: Int? = 300
) -> PaymentTransaction {
    PaymentTransaction(
        id: id, kind: kind, productId: "credit_300", amountVnd: 25000, status: status, credits: credits,
        createdAt: Date(timeIntervalSince1970: 0))
}

private func page(_ ids: [String], next: String? = nil) -> TransactionPage {
    TransactionPage(items: ids.map { item($0) }, nextCursor: next)
}

@Suite("Transaction history (api.md §19.4)")
@MainActor struct TransactionsViewModelTests {
    let repository = FakePaymentRepository()
    let session = makeSession()

    private func makeViewModel(_ filter: TransactionFilter = .topup) -> TransactionsViewModel {
        TransactionsViewModel(filter: filter, repository: repository, session: session)
    }

    @Test("each part asks for its own type, with its own cursor, and loads only once when shown")
    func parts() async {
        repository.enqueuePage(.success(page(["2"], next: "t1")))
        repository.enqueuePage(.success(page(["9"], next: "s1")))
        repository.enqueuePage(.success(page(["1"])))
        let topUps = makeViewModel()
        let plans = makeViewModel(.subscription)
        await topUps.loadIfNeeded()
        await plans.loadIfNeeded()
        await topUps.loadIfNeeded()  // quay lại: không tải nữa
        await topUps.loadMore()
        #expect(repository.types == [.topup, .subscription, .topup])
        #expect(repository.cursors == [nil, nil, "t1"])
        #expect(topUps.items.map(\.id) == ["2", "1"])
        #expect(plans.items.map(\.id) == ["9"])
        #expect(plans.nextCursor == "s1")
    }

    @Test("a title names the product, a renewal and a refund say so, an unknown product shows the kind")
    func titles() {
        func title(_ kind: TransactionKind, _ product: String, credits: Int? = nil) -> String {
            transactionTitle(
                PaymentTransaction(
                    id: "1", kind: kind, productId: product, amountVnd: 1, status: .succeeded, credits: credits,
                    createdAt: Date(timeIntervalSince1970: 0)))
        }
        let pack = L10n.string("payment_pack", "300")
        let monthly = L10n.string("payment_plan_monthly")
        #expect(title(.topup, "credit_300", credits: 300) == pack)
        #expect(title(.refund, "credit_300", credits: -300) == L10n.string("transactions_product_refund", pack))
        #expect(title(.subscriptionPurchase, "monthly") == monthly)
        #expect(title(.subscriptionRenewal, "monthly") == L10n.string("transactions_product_renewal", monthly))
        #expect(title(.refund, "monthly") == L10n.string("transactions_product_refund", monthly))
        #expect(title(.other, "gift") == L10n.string("transactions_kind_other"))
    }

    @Test("pages by cursor, drops duplicates and stops at the end")
    func paging() async {
        repository.enqueuePage(.success(page(["3", "2"], next: "c1")))
        repository.enqueuePage(.success(page(["2", "1"])))
        let viewModel = makeViewModel()
        #expect(viewModel.phase == .loading)
        await viewModel.load()
        await viewModel.loadMore()
        await viewModel.loadMore()
        #expect(viewModel.items.map(\.id) == ["3", "2", "1"])
        #expect(repository.cursors == [nil, "c1"])
    }

    @Test("failures: whole screen first, footer with retry for the next page")
    func failures() async {
        repository.enqueuePage(.failure(.noConnection))
        repository.enqueuePage(.success(page(["2"], next: "c1")))
        repository.enqueuePage(.failure(.noConnection))
        repository.enqueuePage(.success(page(["1"])))
        let viewModel = makeViewModel()
        await viewModel.load()
        #expect(viewModel.phase == .failed(.noConnection))
        await viewModel.load()
        await viewModel.loadMore()
        #expect(viewModel.loadMoreError == .noConnection)
        await viewModel.loadMore()  // chờ Retry
        #expect(repository.cursors.count == 3)
        await viewModel.retryLoadMore()
        #expect(viewModel.items.map(\.id) == ["2", "1"])
    }

    @Test("a result arriving after sign out is dropped")
    func signedOut() async {
        let gate = Gate()
        repository.enqueuePage(.success(page(["1"])), gate: gate)
        let viewModel = makeViewModel()
        let loading = Task { await viewModel.load() }
        while repository.cursors.isEmpty { await Task.yield() }
        await session.logout()
        await gate.open()
        await loading.value
        #expect(viewModel.items.isEmpty)
    }

    @Test("a failed top-up never shows its pack as added; a refund is negative")
    func creditChange() {
        #expect(item("1", status: .failed).creditChange == nil)
        #expect(item("1", status: .unknown).creditChange == nil)
        #expect(item("1").creditChange == 300)
        #expect(item("1", kind: .refund, credits: -300).creditChange == -300)
    }

    @Test("every kind and failure has a name; unknown is Other")
    func texts() {
        #expect(L10n.string("transactions_kind_other", language: "en") == "Other")
        #expect(L10n.string("transactions_kind_other", language: "vi") == "Khác")
        for kind in TransactionKind.allCases {
            #expect(transactionKindText(kind) != "transactions_kind_\(kind.rawValue)")
        }
        for failure in PaymentFailure.allCases {
            #expect(paymentFailureText(failure) != "payment_failure_\(failure.rawValue)")
        }
    }
}
