import Foundation

public struct EvolutionStage: Equatable, Sendable {
    public let pokemon: PokemonSummary
    public let condition: EvolutionCondition?  // nil ở gốc
    public let evolvesTo: [EvolutionStage]
    public init(pokemon: PokemonSummary, condition: EvolutionCondition?, evolvesTo: [EvolutionStage]) {
        self.pokemon = pokemon; self.condition = condition; self.evolvesTo = evolvesTo
    }
}
