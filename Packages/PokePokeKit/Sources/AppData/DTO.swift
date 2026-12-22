import Domain
import Foundation

// JSON của backend (api.md §2–§6). Tên field y hệt JSON. Field không dùng bỏ qua.

struct PokemonItemDTO: Decodable, Sendable {
    let id: Int
    let name: String
    let imageUrl: URL
    let thumbnailUrl: URL
    var model: PokemonSummary { PokemonSummary(id: id, name: name, imageURL: imageUrl, thumbnailURL: thumbnailUrl) }
}

struct PokemonListDTO: Decodable, Sendable { let total: Int; let items: [PokemonItemDTO] }
struct PokemonSearchDTO: Decodable, Sendable { let items: [PokemonItemDTO] }

struct PokemonDetailDTO: Decodable, Sendable {
    struct Ability: Decodable, Sendable { let name: String; let isHidden: Bool }
    struct Stat: Decodable, Sendable { let name: String; let baseValue: Int }
    struct Condition: Decodable, Sendable { let trigger: String; let minLevel: Int?; let item: String? }
    struct Node: Decodable, Sendable { let pokemon: PokemonItemDTO; let condition: Condition?; let evolvesTo: [Node] }

    let id: Int
    let name: String
    let imageUrl: URL
    let thumbnailUrl: URL
    let heightDecimeters: Int
    let weightHectograms: Int
    let baseExperience: Int?
    let types: [String]
    let abilities: [Ability]
    let stats: [Stat]
    let evolutionChain: Node

    var model: PokemonDetail {
        PokemonDetail(
            summary: PokemonSummary(id: id, name: name, imageURL: imageUrl, thumbnailURL: thumbnailUrl),
            heightDecimeters: heightDecimeters,
            weightHectograms: weightHectograms,
            baseExperience: baseExperience,
            types: types.map(PokemonType.init(key:)),
            abilities: abilities.map { PokemonAbility(name: $0.name, isHidden: $0.isHidden) },
            stats: stats.map { PokemonStat(type: StatType(key: $0.name), baseValue: $0.baseValue) },
            evolutionChain: Self.stage(evolutionChain, isRoot: true)
        )
    }

    private static func stage(_ node: Node, isRoot: Bool) -> EvolutionStage {
        EvolutionStage(
            pokemon: node.pokemon.model,
            condition: isRoot ? nil : node.condition.map {
                EvolutionCondition(trigger: EvolutionTrigger(key: $0.trigger), minLevel: $0.minLevel, item: $0.item)
            },
            evolvesTo: node.evolvesTo.map { stage($0, isRoot: false) }
        )
    }
}

struct FavouriteListDTO: Decodable, Sendable { let items: [FavouriteItemDTO] }
struct FavouriteItemDTO: Decodable, Sendable {
    let pokemon: PokemonItemDTO
    let addedAt: Date
    var model: FavouritePokemon { FavouritePokemon(pokemon: pokemon.model, addedAt: addedAt) }
}

struct UserDTO: Decodable, Sendable { let id: String; let email: String; let displayName: String }
struct SessionTokensDTO: Decodable, Sendable {
    let accessToken: String
    let accessTokenExpiresAt: Date
    let refreshToken: String
    let refreshTokenExpiresAt: Date
}
struct LoginResultDTO: Decodable, Sendable { let status: String; let session: SessionTokensDTO?; let user: UserDTO? }
struct RefreshResultDTO: Decodable, Sendable { let session: SessionTokensDTO }
struct RefreshTokenBody: Encodable, Sendable { let refreshToken: String }   // refresh và logout
struct DeviceSessionListDTO: Decodable, Sendable { let items: [DeviceSessionDTO] }
struct DeviceSessionDTO: Decodable, Sendable {
    let id: String; let deviceName: String; let createdAt: Date; let lastUsedAt: Date; let current: Bool
    var model: DeviceSession {
        DeviceSession(id: id, deviceName: deviceName, createdAt: createdAt, lastUsedAt: lastUsedAt, isCurrent: current)
    }
}
struct GoogleLoginBody: Encodable, Sendable { let idToken: String }
