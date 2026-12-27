import Foundation
import PokemonDomain

public struct FavouritePokemon: Equatable, Sendable {
    public let pokemon: PokemonSummary
    public let addedAt: Date
    public init(pokemon: PokemonSummary, addedAt: Date) { self.pokemon = pokemon; self.addedAt = addedAt }
}
