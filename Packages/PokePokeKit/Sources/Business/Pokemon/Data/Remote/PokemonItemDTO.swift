import Foundation
import PokemonDomain

// JSON của backend (docs backend). Tên field y hệt JSON. Field không dùng bỏ qua.

/// `public`: `FavouriteData` / `QuizData` / `ChatbotData` đọc cùng JSON này.
public struct PokemonItemDTO: Decodable, Sendable {
    let id: Int
    let name: String
    let imageUrl: URL
    let thumbnailUrl: URL
    public var model: PokemonSummary { PokemonSummary(id: id, name: name, imageURL: imageUrl, thumbnailURL: thumbnailUrl) }
}
