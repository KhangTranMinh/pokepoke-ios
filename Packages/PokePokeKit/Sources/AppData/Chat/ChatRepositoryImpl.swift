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
