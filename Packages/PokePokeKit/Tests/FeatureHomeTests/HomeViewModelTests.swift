import Core
import Domain
import Navigation
import Testing
import TestSupport
@testable import FeatureHome

@MainActor
struct HomeViewModelTests {
    let repository = FakePokemonRepository()
    let router = Router(isLoggedIn: { true }, isOnboardingCompleted: { true })

    func page(_ ids: ClosedRange<Int>, end: Bool = false, offline: Bool = false) -> Result<PokemonPage, AppError> {
        .success(PokemonPage(items: Fixtures.summaries(ids), isOffline: offline, endReached: end))
    }

    @Test("first load, error then retry")
    func firstLoad() async {
        let viewModel = HomeViewModel(repository: repository, router: router)
        repository.pages[0] = .failure(.noConnection)
        await viewModel.loadIfNeeded()
        #expect(viewModel.phase == .failed(.noConnection))
        repository.pages[0] = page(1...20)
        await viewModel.reload()
        #expect(viewModel.phase == .loaded)
        #expect(viewModel.items.count == 20)
        await viewModel.loadIfNeeded()
        #expect(repository.pageCalls == [0, 0])          // đã có dữ liệu: không tải lại
    }

    @Test("reaching the last items loads the next page once, until the end")
    func loadMore() async throws {
        let viewModel = HomeViewModel(repository: repository, router: router)
        repository.pages[0] = page(1...20)
        repository.pages[20] = page(21...25, end: true)
        await viewModel.loadIfNeeded()
        await viewModel.itemAppeared(Fixtures.summary(5))          // chưa gần cuối
        #expect(repository.pageCalls == [0])
        await viewModel.itemAppeared(Fixtures.summary(16))
        #expect(viewModel.items.count == 25)
        #expect(viewModel.endReached)
        await viewModel.itemAppeared(Fixtures.summary(25))
        #expect(repository.pageCalls == [0, 20])
    }

    @Test("load more error shows retry")
    func loadMoreError() async {
        let viewModel = HomeViewModel(repository: repository, router: router)
        repository.pages[0] = page(1...20)
        repository.pages[20] = .failure(.noConnection)
        await viewModel.loadIfNeeded()
        await viewModel.itemAppeared(Fixtures.summary(20))
        #expect(viewModel.loadMoreError == .noConnection)
        repository.pages[20] = page(21...22, end: true)
        await viewModel.retryLoadMore()
        #expect(viewModel.items.count == 22)
        #expect(viewModel.loadMoreError == nil)
    }

    @Test("refresh failure keeps the list and raises an alert")
    func refreshFails() async {
        let viewModel = HomeViewModel(repository: repository, router: router)
        repository.pages[0] = page(1...20)
        await viewModel.loadIfNeeded()
        repository.pages[0] = .failure(.server(status: 503, code: "upstream_unavailable"))
        await viewModel.refresh()
        #expect(viewModel.items.count == 20)
        #expect(viewModel.error == .server(status: 503, code: "upstream_unavailable"))
    }

    @Test("search found, not found, and clearing the query")
    func search() async {
        let viewModel = HomeViewModel(repository: repository, router: router)
        viewModel.query = " pika "
        repository.searchResult = .success(.found([Fixtures.summary(25)], isOffline: false))
        await viewModel.submitSearch()
        #expect(viewModel.search == .results([Fixtures.summary(25)], isOffline: false))
        #expect(repository.searchCalls == ["pika"])
        repository.searchResult = .success(.notFound)
        await viewModel.submitSearch()
        #expect(viewModel.search == .notFound(query: "pika"))
        viewModel.query = ""
        #expect(viewModel.search == .idle)
    }

    @Test("opening a Pokémon shows details in the home tab")
    func open() {
        let viewModel = HomeViewModel(repository: repository, router: router)
        viewModel.open(Fixtures.summary(25))
        #expect(router.homePath == [.details(pokemonId: 25)])
    }
}
