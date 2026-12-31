import ChatbotDomain
import Foundation
import Networking
import Types

/// Chatbot (docs backend). Không lưu gì trên máy.
public struct ChatbotRepositoryImpl: ChatbotRepository {

    private let client: HTTPClient

    public init(client: HTTPClient) { self.client = client }

    public func intro() async throws(AppError) -> ChatbotIntro {
        let dto = try await client.send(HTTPRequest(.get, "v1/chatbot/intro"), as: ChatbotIntroDTO.self)
        return ChatbotIntro(
            bubbles: dto.bubbles.compactMap(\.model), suggestions: dto.suggestions, creditCost: dto.creditCost,
            creditBalance: dto.creditBalance)
    }

    public func send(messageId: String, text: String, context: String) async throws(AppError) -> ChatbotReply {
        let body = try await appErrorOf {
            try JSONCoding.encoder.encode(ChatbotMessageBody(messageId: messageId, text: text, context: context))
        }
        let dto = try await client.send(HTTPRequest(.post, "v1/chatbot", body: body), as: ChatbotReplyDTO.self)
        return ChatbotReply(
            bubbles: dto.bubbles.compactMap(\.model), suggestions: dto.suggestions,
            actions: dto.actions.compactMap(ChatbotAction.init(rawValue:)), context: dto.context,
            creditCost: dto.creditCost, creditBalance: dto.creditBalance)
    }
}
