import Foundation
import TestSupport
import Testing
import Types

@testable import FavouriteData

struct FavouritesRepositoryTests {
    let transport = FakeTransport()

    @Test("favourites add and remove update the cache")
    func favouritesAddRemove() async throws {
        let database = try FavouriteDatabase.makeContainer(inMemory: true)
        let repository = FavouritesRepositoryImpl(client: try makeBackendClient(transport), container: database)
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
        let database = try FavouriteDatabase.makeContainer(inMemory: true)
        let repository = FavouritesRepositoryImpl(client: try makeBackendClient(transport), container: database)
        transport.on("PUT v1/me/favourites/25", .json(status: 409, body: #"{"error":{"code":"favourite_limit_reached"}}"#))
        await #expect(throws: AppError.server(status: 409, code: "favourite_limit_reached")) {
            try await repository.add(Fixtures.summary(25), addedAt: Date(timeIntervalSince1970: 10))
        }
        #expect(try await repository.cached().isEmpty)
    }

    @Test("favourites fetch replaces the cache")
    func favourites() async throws {
        let database = try FavouriteDatabase.makeContainer(inMemory: true)
        let repository = FavouritesRepositoryImpl(client: try makeBackendClient(transport), container: database)
        transport.on(
            "GET v1/me/favourites",
            .json(
                status: 200,
                body: """
                    {"items":[{"pokemon":{"id":25,"name":"pikachu","imageUrl":"https://x/a.png","thumbnailUrl":"https://x/t.png"},
                               "addedAt":"2026-12-15T10:00:00Z"}]}
                    """))
        #expect(try await repository.fetch().map(\.pokemon.id) == [25])
        #expect(try await repository.cached().map(\.pokemon.id) == [25])
        await repository.clearCache()
        #expect(try await repository.cached().isEmpty)
    }
}
