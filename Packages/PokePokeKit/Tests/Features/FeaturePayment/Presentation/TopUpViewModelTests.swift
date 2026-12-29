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

    @Test("an unfinished payment leaves nothing on either screen", arguments: ["credit_100", "monthly"])
    func unfinished(product: String) async {
        repository.savePendingPayment(PendingPayment(userId: "u1", paymentId: "p1"))
        repository.enqueuePayment(.success(Payment(id: "p1", productId: product, amountVnd: 1, status: .pending)))
        let viewModel = makeViewModel(topUpFlag: false)
        await viewModel.start()
        #expect(!viewModel.isShown)
        for forPlan in [false, true] {
            let state = PurchaseState(viewModel.payments, forPlan: forPlan)
            #expect(!state.isProcessing && state.canPurchase)
            #expect(viewModel.payments.result == nil && viewModel.payments.purchaseFailure == nil)
        }
    }

    @Test("processing shows only on its own screen and locks buying on both", arguments: ["credit_100", "monthly"])
    func processing(product: String) async {
        repository.savePendingPayment(PendingPayment(userId: "u1", paymentId: "p1"))
        repository.enqueuePayment(.success(Payment(id: "p1", productId: product, amountVnd: 1, status: .processing)))
        let viewModel = makeViewModel(topUpFlag: false)
        await viewModel.start()
        let isPlan = product == "monthly"
        #expect(viewModel.isShown == !isPlan)
        #expect(PurchaseState(viewModel.payments, forPlan: false).isProcessing == !isPlan)
        #expect(PurchaseState(viewModel.payments, forPlan: true).isProcessing == isPlan)
        #expect(!PurchaseState(viewModel.payments, forPlan: false).canPurchase)
        #expect(!PurchaseState(viewModel.payments, forPlan: true).canPurchase)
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
