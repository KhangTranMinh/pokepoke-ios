import Foundation

/// PokemonItem trong bubble chat: kèm hệ (api.md §2).
public struct ChatPokemon: Equatable, Sendable {
    public let summary: PokemonSummary
    public let types: [PokemonType]
    public init(summary: PokemonSummary, types: [PokemonType]) {
        self.summary = summary
        self.types = types
    }
}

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

/// Bubble của chatbot (api.md §17.3). Loại lạ hoặc thiếu field → `unknown` (hiện `fallbackText`).
public enum ChatBubble: Equatable, Sendable {
    case text(String)
    case image(pokemonId: Int, url: URL, fallback: String)
    case pokemonCard(ChatPokemon, fallback: String)
    case pokemonList([ChatPokemon], fallback: String)
    case stats(ChatPokemon, stats: [PokemonStat], total: Int, fallback: String)
    case evolutionChain(EvolutionStage, fallback: String)
    case compare(ChatCompareSide, ChatCompareSide, fallback: String)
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

/// Nút mở màn của app (api.md §17.2). Giá trị lạ bị bỏ khi đọc response.
public enum ChatAction: String, Equatable, Sendable {
    case openQuiz = "open_quiz"
    case openTopup = "open_topup"
}

public struct ChatIntro: Equatable, Sendable {
    public let bubbles: [ChatBubble]
    public let suggestions: [String]
    /// Giá một câu được tính.
    public let creditCost: Int
    public let creditBalance: Int
    public init(bubbles: [ChatBubble], suggestions: [String], creditCost: Int, creditBalance: Int) {
        self.bubbles = bubbles
        self.suggestions = suggestions
        self.creditCost = creditCost
        self.creditBalance = creditBalance
    }
}

public struct ChatReply: Equatable, Sendable {
    public let bubbles: [ChatBubble]
    public let suggestions: [String]
    public let actions: [ChatAction]
    /// Chuỗi mờ, gửi lại nguyên văn với câu tiếp theo.
    public let context: String
    public let creditCost: Int
    public let creditBalance: Int
    public init(
        bubbles: [ChatBubble], suggestions: [String], actions: [ChatAction], context: String, creditCost: Int,
        creditBalance: Int
    ) {
        self.bubbles = bubbles
        self.suggestions = suggestions
        self.actions = actions
        self.context = context
        self.creditCost = creditCost
        self.creditBalance = creditBalance
    }
}
