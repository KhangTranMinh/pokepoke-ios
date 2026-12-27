import Foundation
import PokemonDomain
import SwiftData

// Bảng SwiftData. Chỉ dùng BÊN TRONG các @ModelActor của tầng Data — không bao giờ trả ra ngoài
// (PersistentModel không Sendable). Ra ngoài luôn là struct Domain.

@Model
final class CachedPokemon {
    @Attribute(.unique) var id: Int
    var name: String
    var imageURL: URL
    var thumbnailURL: URL
    /// Vị trí trong list (0, 1, 2...). -1 = chưa biết (chỉ thấy qua search / detail).
    var position: Int
    /// `PokemonDetailRecord` đã encode JSON; nil = chưa tải detail.
    var detailData: Data?

    init(_ summary: PokemonSummary, position: Int = -1) {
        id = summary.id
        name = summary.name
        imageURL = summary.imageURL
        thumbnailURL = summary.thumbnailURL
        self.position = position
    }

    func update(_ summary: PokemonSummary) {
        name = summary.name
        imageURL = summary.imageURL
        thumbnailURL = summary.thumbnailURL
    }

    var summary: PokemonSummary { PokemonSummary(id: id, name: name, imageURL: imageURL, thumbnailURL: thumbnailURL) }
}
