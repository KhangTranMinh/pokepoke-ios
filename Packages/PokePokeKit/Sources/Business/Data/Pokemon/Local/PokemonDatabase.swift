import Storage
import SwiftData

/// Cache Pokémon.
public enum PokemonDatabase {
    static let schema = Schema([CachedPokemon.self, CacheValue.self])

    /// App: file `pokemon.store` trong Application Support. Test: `inMemory: true`.
    public static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        try .recreatingIfUnreadable(
            schema: schema,
            configuration: ModelConfiguration("pokemon", schema: schema, isStoredInMemoryOnly: inMemory))
    }
}
