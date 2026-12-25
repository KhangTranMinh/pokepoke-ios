import AppCommon
import Core
import Domain
import Foundation
import SwiftData
import TestSupport
import Testing

@testable import AppData
@testable import Networking

func fixture(_ name: String) throws -> String {
    let url = try #require(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures"))
    return try String(contentsOf: url, encoding: .utf8)
}

func makeClient(_ transport: FakeTransport) throws -> HTTPClient {
    HTTPClient(
        baseURL: try #require(URL(string: "https://dev.pokepoke-khang.duckdns.org/")), transport: transport,
        headers: { [:] }, token: { nil }, onUnauthorized: { _ in }, errorRules: .backend())
}

struct PokemonRepositoryTests {
    let transport = FakeTransport()
    let database: ModelContainer
    let repository: PokemonRepositoryImpl

    init() throws {
        database = try AppDatabase.makeContainer(inMemory: true)
        repository = PokemonRepositoryImpl(client: try makeClient(transport), container: database)
    }

    @Test("online page is parsed and cached, then served offline")
    func pageOfflineFallback() async throws {
        transport.on("GET v1/pokemon", .json(status: 200, body: try fixture("backend_list_0_20")))
        let online = try await repository.page(offset: 0)
        #expect(online.items.count == 20)
        #expect(online.items.first?.name == "bulbasaur")
        #expect(!online.isOffline && !online.endReached)

        transport.on("GET v1/pokemon", .failure(.notConnectedToInternet))
        let offline = try await repository.page(offset: 0)
        #expect(offline.items == online.items)
        #expect(offline.isOffline)
        await #expect(throws: AppError.noConnection) { try await repository.page(offset: 20) }
    }

    @Test("detail with a branching evolution tree survives the cache")
    func detailOffline() async throws {
        transport.on("GET v1/pokemon/133", .json(status: 200, body: try fixture("backend_detail_133")))
        let online = try await repository.detail(id: 133)
        #expect(online.value.evolutionChain.evolvesTo.count > 3)  // Eevee
        #expect(online.value.evolutionChain.condition == nil)

        transport.on("GET v1/pokemon/133", .failure(.timedOut))
        let offline = try await repository.detail(id: 133)
        #expect(offline.value == online.value)
        #expect(offline.isOffline)
    }

    @Test("search: server results, invalid query is notFound, offline searches the cache")
    func search() async throws {
        transport.on("GET v1/pokemon/search", .json(status: 200, body: try fixture("backend_search_pikahcu")))
        guard case .found(let items, false) = try await repository.search(" Pikahcu ") else { Issue.record("not found"); return }
        #expect(items.first?.name == "pikachu")
        #expect(transport.requests.last?.url?.query()?.contains("q=pikahcu") == true)

        transport.on("GET v1/pokemon/search", .json(status: 400, body: #"{"error":{"code":"invalid_parameter"}}"#))
        #expect(try await repository.search("x") == .notFound)

        transport.on("GET v1/pokemon/search", .failure(.notConnectedToInternet))
        guard case .found(let cached, true) = try await repository.search("pika") else { Issue.record("no cache"); return }
        #expect(cached.contains { $0.name == "pikachu" })
        guard case .found(let byId, true) = try await repository.search("25") else { Issue.record("no id"); return }
        #expect(byId.map(\.id) == [25])
    }

    @Test("a Pokémon that moved position no longer occupies its old slot")
    func positionsMove() async throws {
        let cache = PokemonCache(modelContainer: database)
        try await cache.savePage(offset: 0, items: Fixtures.summaries(1...3), total: 10)
        try await cache.savePage(offset: 0, items: [Fixtures.summary(9), Fixtures.summary(2), Fixtures.summary(3)], total: 10)
        #expect(try await cache.page(offset: 0, limit: 20).map(\.id) == [9, 2, 3])
        try await cache.savePage(offset: 4, items: [Fixtures.summary(5)], total: 10)
        #expect(try await cache.page(offset: 0, limit: 20).map(\.id) == [9, 2, 3])  // dừng ở chỗ trống (vị trí 3)
    }
}
