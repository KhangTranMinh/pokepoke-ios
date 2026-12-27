import Foundation
import PokemonDomain

/// PokemonItem trong bubble chat: kèm hệ (api.md §2).
public struct ChatPokemon: Equatable, Sendable {
    public let summary: PokemonSummary
    public let types: [PokemonType]
    public init(summary: PokemonSummary, types: [PokemonType]) {
        self.summary = summary
        self.types = types
    }
}
