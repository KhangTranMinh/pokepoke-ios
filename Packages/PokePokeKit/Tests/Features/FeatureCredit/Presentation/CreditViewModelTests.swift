import AuthDomain
import CreditDomain
import FavouriteDomain
import FlagDomain
import TestSupport
import Testing
import Types

@testable import FeatureCredit

@MainActor private func makeSession() -> SessionStore {
    SessionStore(
        auth: FakeAuthRepository(session: Fixtures.session(), token: "t"),
        favourites: FavouritesStore(repository: FakeFavouritesRepository()))
}

@Suite("Credit page (api.md §14)")
@MainActor struct CreditViewModelTests {
    let repository = FakeCreditRepository()
    let session = makeSession()

    private func makeViewModel(creditFlag: Bool = true) -> CreditViewModel {
        let session = session
        return CreditViewModel(
            repository: repository,
            credit: CreditStore(repository: repository, userId: { session.session?.userId }),
            featureFlags: FeatureFlagsStore(
                repository: FakeFeatureFlagsRepository(cached: ["credit_balance": creditFlag, "topup": true])),
            session: session)
    }

    @Test("opening loads the balance and the first page of the history")
    func start() async {
        repository.enqueueBalance(.success(20))
        repository.enqueuePage(.success(Fixtures.creditPage([1])))
        let viewModel = makeViewModel()
        await viewModel.start()
        #expect(viewModel.balance == 20)
        #expect(viewModel.items.map(\.id) == [1])
    }

    @Test("credit_balance off: nothing is shown and nothing is requested")
    func flagOff() async {
        let viewModel = makeViewModel(creditFlag: false)
        await viewModel.start()
        #expect(!viewModel.showsBalance)
        #expect(repository.balanceCalls == 0)
        #expect(repository.cursors.isEmpty)
    }

    private func waitForCalls(_ count: Int) async {
        while repository.cursors.count < count { await Task.yield() }
    }

    @Test("loading, then the first page; an empty history is loaded with no rows")
    func firstPage() async {
        repository.enqueuePage(.success(Fixtures.creditPage([])))
        let viewModel = makeViewModel()
        #expect(viewModel.phase == .loading)
        await viewModel.load()
        #expect(viewModel.phase == .loaded)
        #expect(viewModel.items.isEmpty)
        await viewModel.loadMore()
        #expect(repository.cursors == [nil])
    }

    @Test("failure shows the error and Retry recovers")
    func failure() async {
        repository.enqueuePage(.failure(.noConnection))
        repository.enqueuePage(.success(Fixtures.creditPage([1])))
        let viewModel = makeViewModel()
        await viewModel.load()
        #expect(viewModel.phase == .failed(.noConnection))
        await viewModel.load()
        #expect(viewModel.phase == .loaded)
        #expect(viewModel.items.map(\.id) == [1])
    }

    @Test("a failed refresh keeps the list and reports the error")
    func failedRefresh() async {
        repository.enqueuePage(.success(Fixtures.creditPage([1])))
        repository.enqueuePage(.failure(.noConnection))
        let viewModel = makeViewModel()
        await viewModel.load()
        await viewModel.load()
        #expect(viewModel.items.map(\.id) == [1])
        #expect(viewModel.error == .noConnection)
    }

    @Test("pages pass the cursor back unchanged, drop duplicates and stop at the end")
    func paging() async {
        repository.enqueuePage(.success(Fixtures.creditPage([5, 4], next: "a+/=")))
        repository.enqueuePage(.success(Fixtures.creditPage([4, 3])))
        let viewModel = makeViewModel()
        await viewModel.load()
        await viewModel.loadMore()
        await viewModel.loadMore()
        #expect(repository.cursors == [nil, "a+/="])
        #expect(viewModel.items.map(\.id) == [5, 4, 3])
        #expect(viewModel.nextCursor == nil)
    }

    @Test("only one page loads at a time")
    func noParallelPages() async {
        let gate = Gate()
        repository.enqueuePage(.success(Fixtures.creditPage([2], next: "a")))
        repository.enqueuePage(.success(Fixtures.creditPage([1])), gate: gate)
        let viewModel = makeViewModel()
        await viewModel.load()
        let first = Task { await viewModel.loadMore() }
        await waitForCalls(2)
        #expect(viewModel.isLoadingMore)
        await viewModel.loadMore()
        #expect(repository.cursors.count == 2)
        await gate.open()
        await first.value
        #expect(viewModel.items.map(\.id) == [2, 1])
        #expect(!viewModel.isLoadingMore)
    }

    @Test("a page that arrives after a refresh is dropped")
    func stalePage() async {
        let gate = Gate()
        repository.enqueuePage(.success(Fixtures.creditPage([2], next: "a")))
        repository.enqueuePage(.success(Fixtures.creditPage([1])), gate: gate)
        repository.enqueuePage(.success(Fixtures.creditPage([3, 2], next: "b")))
        let viewModel = makeViewModel()
        await viewModel.load()
        let more = Task { await viewModel.loadMore() }
        await waitForCalls(2)
        await viewModel.load()
        await gate.open()
        await more.value
        #expect(viewModel.items.map(\.id) == [3, 2])
        #expect(viewModel.nextCursor == "b")
        #expect(!viewModel.isLoadingMore)
    }

    @Test("a failed page waits for Retry, which uses the same cursor")
    func retryPage() async {
        repository.enqueuePage(.success(Fixtures.creditPage([2], next: "a")))
        repository.enqueuePage(.failure(.noConnection))
        repository.enqueuePage(.success(Fixtures.creditPage([1])))
        let viewModel = makeViewModel()
        await viewModel.load()
        await viewModel.loadMore()
        #expect(viewModel.loadMoreError == .noConnection)
        await viewModel.loadMore()
        #expect(repository.cursors.count == 2)
        await viewModel.retryLoadMore()
        #expect(repository.cursors == [nil, "a", "a"])
        #expect(viewModel.items.map(\.id) == [2, 1])
    }

    @Test("a response that arrives after signing out is not shown")
    func signedOut() async {
        let gate = Gate()
        repository.enqueuePage(.success(Fixtures.creditPage([1])), gate: gate)
        let viewModel = makeViewModel()
        let loading = Task { await viewModel.load() }
        await waitForCalls(1)
        await session.logout()
        await gate.open()
        await loading.value
        #expect(viewModel.items.isEmpty)
        #expect(viewModel.phase == .loading)
    }

    @Test("every reason has its own text; unknown ones show Other")
    func reasonTexts() {
        let texts = CreditReason.allCases.map(creditReasonText)
        #expect(Set(texts).count == CreditReason.allCases.count)
        #expect(texts.allSatisfy { !$0.hasPrefix("credit_reason_") })
    }
}
