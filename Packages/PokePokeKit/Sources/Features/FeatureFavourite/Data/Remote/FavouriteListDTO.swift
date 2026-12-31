import FavouriteDomain
import Foundation
import PokemonData

// JSON của backend (docs backend). Tên field y hệt JSON. Field không dùng bỏ qua.

struct FavouriteListDTO: Decodable, Sendable { let items: [FavouriteItemDTO] }

struct FavouriteItemDTO: Decodable, Sendable {
    let pokemon: PokemonItemDTO
    let addedAt: Date
    var model: FavouritePokemon { FavouritePokemon(pokemon: pokemon.model, addedAt: addedAt) }
}
