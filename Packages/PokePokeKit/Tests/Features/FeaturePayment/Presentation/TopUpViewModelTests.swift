import AuthDomain
import CreditDomain
import FavouriteDomain
import FlagDomain
import Foundation
import PaymentDomain
import TestSupport
import Testing
import Types

@testable import FeaturePayment

private let catalog = PaymentCatalog(creditPacks: [CreditPack(id: "credit_100", credits: 100, priceVnd: 10000)])

@MainActor private func makeSession() -> SessionStore {
    SessionStore(
        auth: FakeAuthRepository(session: Fixtures.session(), token: "t"),
        favourites: FavouritesStore(repository: FakeFavouritesRepository()))
}

@Suite("Top-up part of the Credit page (api.md §19.1)")
@MainActor struct TopUpViewModelTests {
    let repository = FakePaymentRepository()
    let creditRepository = FakeCreditRepository()
    let session = makeSession()

    private func makeViewModel(topUpFlag: Bool = true) -> TopUpViewModel {
        let session = session
        let credit = CreditStore(repository: creditRepository, userId: { session.session?.userId })
        return TopUpViewModel(
            repository: repository,
            payments: PaymentStore(repository: repository, credit: credit, userId: { session.session?.userId }),
            session: session,
            featureFlags: FeatureFlagsStore(repository: FakeFeatureFlagsRepository(cached: ["topup": topUpFlag])))
    }

    @Test("loads the packs")
    func load() async {
        repository.enqueueCatalog(.success(catalog))
        let viewModel = makeViewModel()
        #expect(viewModel.phase == .loading)
        await viewModel.start()
        #expect(viewModel.phase == .loaded)
        #expect(viewModel.packs == catalog.creditPacks)
        #expect(viewModel.isShown)
    }

    @Test("topup off: no packs are asked for and the part is hidden")
    func flagOff() async {
        let viewModel = makeViewModel(topUpFlag: false)
        await viewModel.start()
        #expect(!viewModel.showsPacks)
        #expect(!viewModel.isShown)
        #expect(viewModel.packs.isEmpty)
    }

    @Test("topup off with an unfinished payment: the part stays, without packs")
    func flagOffPending() {
        repository.savePendingPayment(
            PendingPayment(
                userId: "u1", paymentId: "p1", productId: "credit_100", checkoutURL: URL(fileURLWithPath: "/pay")))
        let viewModel = makeViewModel(topUpFlag: false)
        #expect(!viewModel.showsPacks)
        #expect(viewModel.isShown)
    }

    @Test("only a successful payment asks for the history to be reloaded", arguments: [true, false])
    func succeeded(isSuccess: Bool) async {
        repository.savePendingPayment(
            PendingPayment(
                userId: "u1", paymentId: "p1", productId: "credit_100", checkoutURL: URL(fileURLWithPath: "/pay")))
        repository.enqueuePayment(
            .success(
                Payment(
                    id: "p1", productId: "credit_100", amountVnd: 10000, status: isSuccess ? .succeeded : .canceled,
                    creditBalance: 120)))
        let viewModel = makeViewModel(topUpFlag: false)
        await viewModel.start()
        #expect(viewModel.succeededPaymentId == (isSuccess ? "p1" : nil))
        #expect(viewModel.isShown)
    }

    @Test("failure, then retry; a later failure keeps the loaded packs")
    func failure() async {
        repository.enqueueCatalog(.failure(.noConnection))
        repository.enqueueCatalog(.success(catalog))
        repository.enqueueCatalog(.failure(.noConnection))
        let viewModel = makeViewModel()
        await viewModel.load()
        #expect(viewModel.phase == .failed(.noConnection))
        await viewModel.load()
        await viewModel.load()
        #expect(viewModel.phase == .loaded)
        #expect(viewModel.packs == catalog.creditPacks)
    }

    @Test("an empty list (flag off on the server) is loaded with nothing to buy")
    func empty() async {
        repository.enqueueCatalog(.success(PaymentCatalog(creditPacks: [])))
        let viewModel = makeViewModel()
        await viewModel.load()
        #expect(viewModel.phase == .loaded)
        #expect(viewModel.packs.isEmpty)
    }
}
