import FavouriteDomain
import Foundation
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
