import Domain
import Foundation
import SwiftData
import TestSupport
import Testing
import Types

@testable import AppData

struct RepositoryBehaviourTests {
    let transport = FakeTransport()

    private func listBody(ids: ClosedRange<Int>, total: Int) -> String {
        let items = ids.map {
            #"{"id":\#($0),"name":"p\#($0)","imageUrl":"https://x/a/\#($0).png","thumbnailUrl":"https://x/t/\#($0).png"}"#
        }
        return #"{"offset":\#(ids.lowerBound - 1),"limit":20,"total":\#(total),"items":[\#(items.joined(separator: ","))]}"#
    }

    @Test("page at offset 20 is stored at positions 20...39 and leaves the first page empty")
    func pageAtOffsetTwenty() async throws {
        let database = try AppDatabase.makeContainer(inMemory: true)
        let repository = PokemonRepositoryImpl(client: try makeClient(transport), container: database)
        transport.on("GET v1/pokemon", .json(status: 200, body: listBody(ids: 21...40, total: 45)))
        let page = try await repository.page(offset: 20)
        #expect(page.items.map(\.id) == Array(21...40))
        #expect(!page.endReached)  // 20 + 20 < 45

        let cache = PokemonCache(modelContainer: database)
        #expect(try await cache.page(offset: 20, limit: 20).map(\.id) == Array(21...40))
        #expect(try await cache.page(offset: 0, limit: 20).isEmpty)
        #expect(try await cache.total() == 45)

        transport.on("GET v1/pokemon", .failure(.notConnectedToInternet))
        let offline = try await repository.page(offset: 20)
        #expect(offline.isOffline && offline.items.map(\.id) == Array(21...40))
        await #expect(throws: AppError.noConnection) { try await repository.page(offset: 0) }
    }

    @Test("detail 404 is notFound, not a cache fallback")
    func detailNotFound() async throws {
        let database = try AppDatabase.makeContainer(inMemory: true)
        let repository = PokemonRepositoryImpl(client: try makeClient(transport), container: database)
        transport.on("GET v1/pokemon/99999", .json(status: 404, body: #"{"error":{"code":"not_found"}}"#))
        await #expect(throws: AppError.notFound) { try await repository.detail(id: 99999) }
    }

    @Test("favourites add and remove update the cache")
    func favouritesAddRemove() async throws {
        let database = try AppDatabase.makeContainer(inMemory: true)
        let repository = FavouritesRepositoryImpl(client: try makeClient(transport), container: database)
        transport.on("PUT v1/me/favourites/25", .json(status: 204, body: ""))
        transport.on("PUT v1/me/favourites/1", .json(status: 204, body: ""))
        transport.on("DELETE v1/me/favourites/25", .json(status: 204, body: ""))

        try await repository.add(Fixtures.summary(25), addedAt: Date(timeIntervalSince1970: 10))
        try await repository.add(Fixtures.summary(1), addedAt: Date(timeIntervalSince1970: 20))
        #expect(try await repository.cached().map(\.pokemon.id) == [1, 25])  // mới thêm trước

        try await repository.remove(pokemonId: 25)
        #expect(try await repository.cached().map(\.pokemon.id) == [1])
    }

    @Test("failed add does not touch the cache")
    func failedAddKeepsCache() async throws {
        let database = try AppDatabase.makeContainer(inMemory: true)
        let repository = FavouritesRepositoryImpl(client: try makeClient(transport), container: database)
        transport.on("PUT v1/me/favourites/25", .json(status: 409, body: #"{"error":{"code":"favourite_limit_reached"}}"#))
        await #expect(throws: AppError.server(status: 409, code: "favourite_limit_reached")) {
            try await repository.add(Fixtures.summary(25), addedAt: Date(timeIntervalSince1970: 10))
        }
        #expect(try await repository.cached().isEmpty)
    }

    @Test("refreshAccount with a different user id is notFound and keeps the stored session")
    func refreshAccountOtherUser() async throws {
        transport.on(
            "POST v1/auth/google",
            .json(
                status: 200,
                body: """
                    {"status":"authenticated","session":{"accessToken":"acc","accessTokenExpiresAt":"2027-01-01T00:15:00Z",
                     "refreshToken":"ref","refreshTokenExpiresAt":"2027-01-31T00:00:00Z"},
                     "user":{"id":"u1","email":"ash@example.com","displayName":"Ash"}}
                    """))
        let secure = InMemorySecureStore()
        // `now` cố định: Date.now đi qua chuỗi timeIntervalSince1970 có thể lệch 1 ulp → so sánh == chập chờn.
        let repository = AuthRepositoryImpl(
            client: try makeClient(transport), secure: secure, tokens: TokenStore(secure: secure),
            now: { Date(timeIntervalSince1970: 1_700_000_000) })
        let session = try await repository.login(googleIdToken: "g")

        transport.on("GET v1/me", .json(status: 200, body: #"{"id":"u2","email":"b@example.com","displayName":"Misty"}"#))
        await #expect(throws: AppError.notFound) { try await repository.refreshAccount() }
        #expect(repository.storedSession() == session)

        transport.on("GET v1/me", .json(status: 200, body: #"{"id":"u1","email":"new@example.com","displayName":"Ash K"}"#))
        let fresh = try await repository.refreshAccount()
        #expect(fresh.email == "new@example.com")
        #expect(fresh.loggedInAt == session.loggedInAt)
    }
}
