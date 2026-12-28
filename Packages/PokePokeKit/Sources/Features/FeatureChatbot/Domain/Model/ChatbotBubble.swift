import Foundation
import PokemonDomain

/// Bubble của chatbot (api.md §17.3). Loại lạ hoặc thiếu field → `unknown` (hiện `fallbackText`).
public enum ChatbotBubble: Equatable, Sendable {
    case text(String)
    case image(pokemonId: Int, url: URL, fallback: String)
    case pokemonCard(ChatbotPokemon, fallback: String)
    case pokemonList([ChatbotPokemon], fallback: String)
    case stats(ChatbotPokemon, stats: [PokemonStat], total: Int, fallback: String)
    case evolutionChain(EvolutionStage, fallback: String)
    case compare(ChatbotCompareSide, ChatbotCompareSide, fallback: String)
    case unknown(fallback: String)

    /// Chữ đại diện cho VoiceOver đọc.
    public var spokenText: String {
        switch self {
        case .text(let text): text
        case .image(_, _, let fallback), .pokemonCard(_, let fallback), .pokemonList(_, let fallback),
            .stats(_, _, _, let fallback), .evolutionChain(_, let fallback), .compare(_, _, let fallback),
            .unknown(let fallback):
            fallback
        }
    }
}
