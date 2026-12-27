import Foundation
import PokemonDomain

struct PokemonSummaryRecord: Codable, Sendable, Equatable {
    let id: Int
    let name: String
    let imageURL: URL
    let thumbnailURL: URL

    init(_ model: PokemonSummary) {
        id = model.id; name = model.name; imageURL = model.imageURL; thumbnailURL = model.thumbnailURL
    }
    var model: PokemonSummary { PokemonSummary(id: id, name: name, imageURL: imageURL, thumbnailURL: thumbnailURL) }
}
