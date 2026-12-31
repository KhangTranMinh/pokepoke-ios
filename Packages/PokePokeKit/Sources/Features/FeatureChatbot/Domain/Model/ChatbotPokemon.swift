import Foundation
import PokemonDomain

/// PokemonItem trong bubble chatbot: kèm hệ (docs backend).
public struct ChatbotPokemon: Equatable, Sendable {
    public let summary: PokemonSummary
    public let types: [PokemonType]
    public init(summary: PokemonSummary, types: [PokemonType]) {
        self.summary = summary
        self.types = types
    }
}
