import Foundation
import PokemonDomain

/// `public` (cùng `Stat`, `Node`, `stage`): `ChatbotData` đọc cùng JSON này trong bubble.
public struct PokemonDetailDTO: Decodable, Sendable {
    struct Ability: Decodable, Sendable { let name: String; let isHidden: Bool }
    public struct Stat: Decodable, Sendable { public let name: String; public let baseValue: Int }
    struct Condition: Decodable, Sendable { let trigger: String; let minLevel: Int?; let item: String? }
    public struct Node: Decodable, Sendable { let pokemon: PokemonItemDTO; let condition: Condition?; let evolvesTo: [Node] }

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

    public static func stage(_ node: Node, isRoot: Bool) -> EvolutionStage {
        EvolutionStage(
            pokemon: node.pokemon.model,
            condition: isRoot
                ? nil
                : node.condition.map {
                    EvolutionCondition(trigger: EvolutionTrigger(key: $0.trigger), minLevel: $0.minLevel, item: $0.item)
                },
            evolvesTo: node.evolvesTo.map { stage($0, isRoot: false) }
        )
    }
}
