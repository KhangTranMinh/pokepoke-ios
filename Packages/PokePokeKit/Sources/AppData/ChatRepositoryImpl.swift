import Core
import Domain
import Foundation
import Networking

/// Chatbot (api.md §17). Không lưu gì trên máy.
public struct ChatRepositoryImpl: ChatRepository {
    struct IntroDTO: Decodable {
        let bubbles: [BubbleDTO]
        let suggestions: [String]
        let creditCost: Int
        let creditBalance: Int
    }

    struct ReplyDTO: Decodable {
        let bubbles: [BubbleDTO]
        let suggestions: [String]
        let actions: [String]
        let context: String
        let creditCost: Int
        let creditBalance: Int
    }

    struct MessageDTO: Encodable {
        let messageId: String
        let text: String
        let context: String
    }

    /// Không bao giờ throw: một bubble hỏng không được làm mất cả câu trả lời.
    /// Loại lạ / thiếu field → `unknown(fallbackText)`; không có cả `fallbackText` → bỏ.
    struct BubbleDTO: Decodable {
        let model: ChatBubble?

        private struct Item: Decodable {
            let id: Int
            let name: String
            let imageUrl: URL
            let thumbnailUrl: URL
            let types: [String]
            var model: ChatPokemon {
                ChatPokemon(
                    summary: PokemonSummary(id: id, name: name, imageURL: imageUrl, thumbnailURL: thumbnailUrl),
                    types: types.map(PokemonType.init(key:)))
            }
        }

        private struct Side: Decodable {
            let pokemon: Item
            let stats: [PokemonDetailDTO.Stat]
            let total: Int
            let heightDecimeters: Int
            let weightHectograms: Int
            var model: ChatCompareSide {
                ChatCompareSide(
                    pokemon: pokemon.model, stats: stats.map(BubbleDTO.stat), total: total,
                    heightDecimeters: heightDecimeters, weightHectograms: weightHectograms)
            }
        }

        private enum Key: String, CodingKey {
            case type, text, fallbackText, pokemonId, imageUrl, pokemon, items, stats, total, chain, left, right
        }

        private struct Empty: Error {}

        init(from decoder: any Decoder) {
            guard let values = try? decoder.container(keyedBy: Key.self) else {
                model = nil
                return
            }
            let fallback = (try? values.decode(String.self, forKey: .fallbackText)) ?? ""
            if let known = try? Self.decode(values, fallback: fallback) {
                model = known
            } else {
                model = fallback.isEmpty ? nil : .unknown(fallback: fallback)
            }
        }

        private static func stat(_ dto: PokemonDetailDTO.Stat) -> PokemonStat {
            PokemonStat(type: StatType(key: dto.name), baseValue: dto.baseValue)
        }

        /// nil = loại lạ.
        private static func decode(_ values: KeyedDecodingContainer<Key>, fallback: String) throws -> ChatBubble? {
            switch try values.decode(String.self, forKey: .type) {
            case "text":
                return .text(try values.decode(String.self, forKey: .text))
            case "image":
                return .image(
                    pokemonId: try values.decode(Int.self, forKey: .pokemonId),
                    url: try values.decode(URL.self, forKey: .imageUrl), fallback: fallback)
            case "pokemon_card":
                return .pokemonCard(try values.decode(Item.self, forKey: .pokemon).model, fallback: fallback)
            case "pokemon_list":
                let items = try values.decode([Item].self, forKey: .items)
                guard !items.isEmpty else { throw Empty() }
                return .pokemonList(items.map(\.model), fallback: fallback)
            case "stats":
                return .stats(
                    try values.decode(Item.self, forKey: .pokemon).model,
                    stats: try values.decode([PokemonDetailDTO.Stat].self, forKey: .stats).map(stat),
                    total: try values.decode(Int.self, forKey: .total), fallback: fallback)
            case "evolution_chain":
                let chain = try values.decode(PokemonDetailDTO.Node.self, forKey: .chain)
                return .evolutionChain(PokemonDetailDTO.stage(chain, isRoot: true), fallback: fallback)
            case "compare":
                return .compare(
                    try values.decode(Side.self, forKey: .left).model,
                    try values.decode(Side.self, forKey: .right).model, fallback: fallback)
            default:
                return nil
            }
        }
    }

    private let client: HTTPClient

    public init(client: HTTPClient) { self.client = client }

    public func intro() async throws(AppError) -> ChatIntro {
        let dto = try await client.send(HTTPRequest(.get, "v1/chat/intro"), as: IntroDTO.self)
        return ChatIntro(
            bubbles: dto.bubbles.compactMap(\.model), suggestions: dto.suggestions, creditCost: dto.creditCost,
            creditBalance: dto.creditBalance)
    }

    public func send(messageId: String, text: String, context: String) async throws(AppError) -> ChatReply {
        let body = try await appErrorOf {
            try JSONCoding.encoder.encode(MessageDTO(messageId: messageId, text: text, context: context))
        }
        let dto = try await client.send(HTTPRequest(.post, "v1/chat", body: body), as: ReplyDTO.self)
        return ChatReply(
            bubbles: dto.bubbles.compactMap(\.model), suggestions: dto.suggestions,
            actions: dto.actions.compactMap(ChatAction.init(rawValue:)), context: dto.context,
            creditCost: dto.creditCost, creditBalance: dto.creditBalance)
    }
}
