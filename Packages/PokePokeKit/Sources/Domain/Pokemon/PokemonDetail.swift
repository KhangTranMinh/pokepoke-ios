import Foundation

public struct PokemonDetail: Equatable, Sendable {
    public let summary: PokemonSummary
    public let heightDecimeters: Int
    public let weightHectograms: Int
    public let baseExperience: Int?
    public let types: [PokemonType]  // theo thứ tự server
    public let abilities: [PokemonAbility]
    public let stats: [PokemonStat]
    public let evolutionChain: EvolutionStage  // gốc của chuỗi
    public init(
        summary: PokemonSummary, heightDecimeters: Int, weightHectograms: Int, baseExperience: Int?,
        types: [PokemonType], abilities: [PokemonAbility], stats: [PokemonStat], evolutionChain: EvolutionStage
    ) {
        self.summary = summary; self.heightDecimeters = heightDecimeters; self.weightHectograms = weightHectograms
        self.baseExperience = baseExperience; self.types = types; self.abilities = abilities; self.stats = stats
        self.evolutionChain = evolutionChain
    }
}
