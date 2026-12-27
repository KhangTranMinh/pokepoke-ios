import FavouriteDomain
import Foundation
import Networking
import PokemonDomain
import SwiftData
import Types
import os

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
