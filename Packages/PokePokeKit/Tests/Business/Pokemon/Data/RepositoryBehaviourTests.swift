import Foundation
import TestSupport
import Testing
import Types

@testable import PokemonData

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
        let database = try PokemonDatabase.makeContainer(inMemory: true)
        let repository = PokemonRepositoryImpl(client: try makeBackendClient(transport), container: database)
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
        let database = try PokemonDatabase.makeContainer(inMemory: true)
        let repository = PokemonRepositoryImpl(client: try makeBackendClient(transport), container: database)
        transport.on("GET v1/pokemon/99999", .json(status: 404, body: #"{"error":{"code":"not_found"}}"#))
        await #expect(throws: AppError.notFound) { try await repository.detail(id: 99999) }
    }
}
