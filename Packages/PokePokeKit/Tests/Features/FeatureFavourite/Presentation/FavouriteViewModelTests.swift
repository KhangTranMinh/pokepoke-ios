import AuthDomain
import FavouriteDomain
import Navigation
import TestSupport
import Testing
import Types

@testable import FeatureFavourite

@MainActor
struct FavouriteViewModelTests {
    let favouritesRepository = FakeFavouritesRepository()
    let router = Router(isLoggedIn: { true }, isOnboardingCompleted: { true })

    func makeViewModel(loggedIn: Bool = true) -> (FavouriteViewModel, FavouritesStore) {
        let store = FavouritesStore(repository: favouritesRepository)
        let auth = FakeAuthRepository(session: loggedIn ? Fixtures.session() : nil)
        let session = SessionStore(auth: auth, favourites: store)
        return (FavouriteViewModel(session: session, favourites: store, router: router), store)
    }

    @Test("logged out shows the login prompt and login presents the sheet")
    func loggedOut() {
        let (viewModel, _) = makeViewModel(loggedIn: false)
        #expect(viewModel.content == .loggedOut)
        viewModel.login()
        #expect(router.isLoginPresented)
    }

    @Test("logged in and syncing shows loading, then empty when the sync finishes with nothing")
    func loadingThenEmpty() async {
        let (viewModel, store) = makeViewModel()
        #expect(viewModel.content == .loading)  // idle
        let gate = Gate()
        favouritesRepository.fetchGate = gate
        let sync = Task { await viewModel.refresh() }
        // Đếm lần gọi (không lùi lại) thay vì chờ `.syncing` thoáng qua: hụt là vòng lặp chạy mãi.
        while favouritesRepository.fetchCount == 0 { await Task.yield() }
        #expect(store.syncState == .syncing)
        #expect(viewModel.content == .loading)
        await gate.open()
        await sync.value
        #expect(viewModel.content == .empty)
    }

    @Test("synced favourites are shown as items")
    func items() async {
        let (viewModel, _) = makeViewModel()
        favouritesRepository.fetchResult = .success([Fixtures.favourite(25), Fixtures.favourite(1)])
        await viewModel.refresh()
        #expect(viewModel.content == .items([Fixtures.summary(25), Fixtures.summary(1)]))
        #expect(!viewModel.isOffline)
    }

    @Test("network error while empty shows failed, retry shows items")
    func failedThenRetry() async {
        let (viewModel, _) = makeViewModel()
        favouritesRepository.fetchResult = .failure(.noConnection)
        await viewModel.refresh()
        #expect(viewModel.content == .failed(.noConnection))
        favouritesRepository.fetchResult = .success([Fixtures.favourite(25)])
        await viewModel.refresh()
        #expect(viewModel.content == .items([Fixtures.summary(25)]))
    }

    @Test("sync error with cached items keeps the items and reports offline")
    func offlineWithItems() async {
        let (viewModel, store) = makeViewModel()
        favouritesRepository.cachedItems = [Fixtures.favourite(25)]
        await store.loadCache()
        favouritesRepository.fetchResult = .failure(.noConnection)
        await viewModel.refresh()
        #expect(viewModel.content == .items([Fixtures.summary(25)]))
        #expect(viewModel.isOffline)
        favouritesRepository.fetchResult = .failure(.server(status: 503, code: nil))
        await viewModel.refresh()
        #expect(viewModel.content == .items([Fixtures.summary(25)]))
        #expect(!viewModel.isOffline)  // chỉ mất mạng mới là offline
    }

    @Test("remove deletes the item")
    func remove() async {
        let (viewModel, _) = makeViewModel()
        favouritesRepository.fetchResult = .success([Fixtures.favourite(25), Fixtures.favourite(1)])
        await viewModel.refresh()
        await viewModel.remove(Fixtures.summary(25))
        #expect(viewModel.content == .items([Fixtures.summary(1)]))
        #expect(favouritesRepository.removed == [25])
        #expect(viewModel.error == nil)
    }

    @Test("remove failure raises an alert and the item comes back")
    func removeFails() async {
        let (viewModel, _) = makeViewModel()
        favouritesRepository.fetchResult = .success([Fixtures.favourite(25), Fixtures.favourite(1)])
        await viewModel.refresh()
        favouritesRepository.removeError = .noConnection
        await viewModel.remove(Fixtures.summary(25))
        #expect(viewModel.error == .noConnection)
        #expect(viewModel.content == .items([Fixtures.summary(25), Fixtures.summary(1)]))
    }

    @Test("open shows details in the favourite tab")
    func open() {
        let (viewModel, _) = makeViewModel()
        viewModel.open(Fixtures.summary(25))
        #expect(router.favouritePath == [.details(pokemonId: 25)])
        #expect(router.selectedTab == .favourite)
    }
}
