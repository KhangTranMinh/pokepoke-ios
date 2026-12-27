import AuthDomain
import CreditDomain
import FavouriteDomain
import FlagDomain
import Foundation
import ShopDomain
import TestSupport
import Testing
import Types

@testable import FeatureShop

private let catalog = ShopCatalog(creditPacks: [CreditPack(id: "credit_100", credits: 100, priceVnd: 10000)])

@MainActor private func makeSession() -> SessionStore {
    SessionStore(
        auth: FakeAuthRepository(session: Fixtures.session(), token: "t"),
        favourites: FavouritesStore(repository: FakeFavouritesRepository()))
}

@Suite("Shop screen (api.md §19.1)")
@MainActor struct ShopViewModelTests {
    let repository = FakeShopRepository()
    let creditRepository = FakeCreditRepository()
    let session = makeSession()

    private func makeViewModel(creditFlag: Bool = true) -> ShopViewModel {
        let session = session
        let credit = CreditStore(repository: creditRepository, userId: { session.session?.userId })
        return ShopViewModel(
            repository: repository,
            payments: PaymentStore(repository: repository, credit: credit, userId: { session.session?.userId }),
            session: session, credit: credit,
            featureFlags: FeatureFlagsStore(
                repository: FakeFeatureFlagsRepository(cached: ["topup": true, "credit_balance": creditFlag])))
    }

    @Test("loads the packs and the balance")
    func load() async {
        repository.enqueueCatalog(.success(catalog))
        creditRepository.enqueueBalance(.success(20))
        let viewModel = makeViewModel()
        #expect(viewModel.phase == .loading)
        await viewModel.start()
        #expect(viewModel.phase == .loaded)
        #expect(viewModel.packs == catalog.creditPacks)
        #expect(viewModel.balance == 20)
    }

    @Test("the row to the subscription screen follows its flag", arguments: [true, false])
    func subscriptionRow(isOn: Bool) {
        let session = session
        let credit = CreditStore(repository: creditRepository, userId: { session.session?.userId })
        let viewModel = ShopViewModel(
            repository: repository,
            payments: PaymentStore(repository: repository, credit: credit, userId: { session.session?.userId }),
            session: session, credit: credit,
            featureFlags: FeatureFlagsStore(repository: FakeFeatureFlagsRepository(cached: ["subscription": isOn])))
        #expect(viewModel.showsSubscription == isOn)
    }

    @Test("failure, then retry; a later failure keeps the loaded packs")
    func failure() async {
        repository.enqueueCatalog(.failure(.noConnection))
        repository.enqueueCatalog(.success(catalog))
        repository.enqueueCatalog(.failure(.noConnection))
        let viewModel = makeViewModel(creditFlag: false)
        await viewModel.load()
        #expect(viewModel.phase == .failed(.noConnection))
        await viewModel.load()
        await viewModel.load()
        #expect(viewModel.phase == .loaded)
        #expect(viewModel.packs == catalog.creditPacks)
        #expect(viewModel.balance == nil)
    }

    @Test("an empty list (flag off on the server) is loaded with nothing to buy")
    func empty() async {
        repository.enqueueCatalog(.success(ShopCatalog(creditPacks: [])))
        let viewModel = makeViewModel()
        await viewModel.load()
        #expect(viewModel.phase == .loaded)
        #expect(viewModel.packs.isEmpty)
    }
}
