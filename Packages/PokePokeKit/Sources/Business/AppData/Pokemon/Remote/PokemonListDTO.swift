import Foundation

struct PokemonListDTO: Decodable, Sendable { let total: Int; let items: [PokemonItemDTO] }
