import Domain
import SharedState
import TestSupport
import Testing
import Types

@MainActor
struct FavouritesStoreTests {
    let repository = FakeFavouritesRepository()

    @Test("toggle adds optimistically and keeps it on success")
    func addSucceeds() async throws {
        let store = FavouritesStore(repository: repository)
        let added = try await store.toggle(Fixtures.summary(25))
        #expect(added)
        #expect(store.isFavourite(25))
        #expect(repository.added == [25])
    }

    @Test("failed add is rolled back, 401 is not")
    func addFails() async {
        let store = FavouritesStore(repository: repository)
        repository.addError = .server(status: 409, code: "favourite_limit_reached")
        await #expect(throws: AppError.server(status: 409, code: "favourite_limit_reached")) {
            try await store.toggle(Fixtures.summary(25))
        }
        #expect(!store.isFavourite(25))

        repository.addError = .server(status: 401, code: "unauthorized")
        _ = try? await store.toggle(Fixtures.summary(26))
        #expect(store.isFavourite(26))  // SessionStore sẽ clear() cả list
    }

    @Test("failed remove puts the item back at its place")
    func removeFails() async throws {
        repository.fetchResult = .success([Fixtures.favourite(1, at: 3), Fixtures.favourite(2, at: 2), Fixtures.favourite(3, at: 1)])
        let store = FavouritesStore(repository: repository)
        await store.sync()
        repository.removeError = .noConnection
        await #expect(throws: AppError.noConnection) { try await store.remove(pokemonId: 2) }
        #expect(store.items.map(\.pokemon.id) == [1, 2, 3])
    }

    @Test("overlapping syncs share one request")
    func singleFlight() async {
        let store = FavouritesStore(repository: repository)
        async let first: Void = store.sync()
        async let second: Void = store.sync()
        _ = await (first, second)
        #expect(repository.fetchCount == 1)
        #expect(store.syncState == .synced)
    }

    @Test("clear during a sync drops the late result")
    func clearWins() async {
        repository.fetchResult = .success([Fixtures.favourite(1)])
        let gate = Gate()
        repository.fetchGate = gate
        let store = FavouritesStore(repository: repository)
        let sync = Task { await store.sync() }
        while repository.fetchCount == 0 { await Task.yield() }  // request đang bay (cổng giữ lại)
        await store.clear()
        await gate.open()
        await sync.value
        #expect(store.items.isEmpty)
        #expect(repository.clearCount == 1)
    }
}
