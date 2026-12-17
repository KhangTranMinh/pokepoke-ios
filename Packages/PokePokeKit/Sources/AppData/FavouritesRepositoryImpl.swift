import Core
import Domain
import Foundation
import Networking
import os
import SwiftData

@ModelActor
actor FavouritesCache {
    func all() throws -> [FavouritePokemon] {
        try modelContext.fetch(FetchDescriptor<CachedFavourite>(sortBy: [SortDescriptor(\.addedAt, order: .reverse)])).map(\.model)
    }

    func replaceAll(_ items: [FavouritePokemon]) throws {
        try modelContext.delete(model: CachedFavourite.self)
        for item in items { modelContext.insert(CachedFavourite(item)) }
        try modelContext.save()
    }

    func insert(_ item: FavouritePokemon) throws {
        let id = item.pokemon.id
        if try modelContext.fetch(FetchDescriptor<CachedFavourite>(predicate: #Predicate { $0.pokemonId == id })).isEmpty {
            modelContext.insert(CachedFavourite(item))
            try modelContext.save()
        }
    }

    func delete(pokemonId: Int) throws {
        try modelContext.delete(model: CachedFavourite.self, where: #Predicate { $0.pokemonId == pokemonId })
        try modelContext.save()
    }

    func clear() throws {
        try modelContext.delete(model: CachedFavourite.self)
        try modelContext.save()
    }
}

public struct FavouritesRepositoryImpl: FavouritesRepository {
    private let client: HTTPClient
    private let cache: FavouritesCache
    private let log = Logger(subsystem: "pokepoke", category: "FavouritesRepository")

    public init(client: HTTPClient, container: ModelContainer) {
        self.client = client
        cache = FavouritesCache(modelContainer: container)
    }

    public func cached() async throws(AppError) -> [FavouritePokemon] {
        do { return try await cache.all() } catch { throw .storage }
    }

    public func fetch() async throws(AppError) -> [FavouritePokemon] {
        let items = try await client.send(HTTPRequest(.get, "v1/me/favourites"), as: FavouriteListDTO.self).items.map(\.model)
        do { try await cache.replaceAll(items) } catch { log.error("replaceAll: \(error)") }
        return items
    }

    public func add(_ pokemon: PokemonSummary, addedAt: Date) async throws(AppError) {
        try await client.send(HTTPRequest(.put, "v1/me/favourites/\(pokemon.id)"))
        do { try await cache.insert(FavouritePokemon(pokemon: pokemon, addedAt: addedAt)) } catch { log.error("insert: \(error)") }
    }

    public func remove(pokemonId: Int) async throws(AppError) {
        try await client.send(HTTPRequest(.delete, "v1/me/favourites/\(pokemonId)"))
        do { try await cache.delete(pokemonId: pokemonId) } catch { log.error("delete: \(error)") }
    }

    public func clearCache() async {
        do { try await cache.clear() } catch { log.error("clear: \(error)") }
    }
}
