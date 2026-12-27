import FavouriteDomain
import Foundation
import PokemonDomain
import SwiftData

// Bảng SwiftData. Chỉ dùng BÊN TRONG các @ModelActor của tầng Data — không bao giờ trả ra ngoài
// (PersistentModel không Sendable). Ra ngoài luôn là struct Domain.

@Model
final class CachedFavourite {
    @Attribute(.unique) var pokemonId: Int
    var name: String
    var imageURL: URL
    var thumbnailURL: URL
    var addedAt: Date

    init(_ favourite: FavouritePokemon) {
        pokemonId = favourite.pokemon.id
        name = favourite.pokemon.name
        imageURL = favourite.pokemon.imageURL
        thumbnailURL = favourite.pokemon.thumbnailURL
        addedAt = favourite.addedAt
    }

    var model: FavouritePokemon {
        FavouritePokemon(
            pokemon: PokemonSummary(id: pokemonId, name: name, imageURL: imageURL, thumbnailURL: thumbnailURL),
            addedAt: addedAt)
    }
}
