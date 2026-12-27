import Foundation
import PokemonDomain

/// Một bên của bubble `compare`.
public struct ChatCompareSide: Equatable, Sendable {
    public let pokemon: ChatPokemon
    public let stats: [PokemonStat]
    public let total: Int
    public let heightDecimeters: Int
    public let weightHectograms: Int
    public init(pokemon: ChatPokemon, stats: [PokemonStat], total: Int, heightDecimeters: Int, weightHectograms: Int) {
        self.pokemon = pokemon
        self.stats = stats
        self.total = total
        self.heightDecimeters = heightDecimeters
        self.weightHectograms = weightHectograms
    }
}
