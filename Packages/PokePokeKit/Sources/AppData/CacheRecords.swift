import Domain
import Foundation

// Bản ghi Codable của detail, lưu thành `Data` trong cột `CachedPokemon.detailData` (cây tiến hóa lồng nhau,
// không cần truy vấn → không tách bảng). Domain không biết các kiểu này. Enum lưu bằng rawValue (key API).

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

struct PokemonDetailRecord: Codable, Sendable, Equatable {
    struct Ability: Codable, Sendable, Equatable { let name: String; let isHidden: Bool }
    struct Stat: Codable, Sendable, Equatable { let type: String; let baseValue: Int }
    struct Condition: Codable, Sendable, Equatable { let trigger: String; let minLevel: Int?; let item: String? }
    struct Stage: Codable, Sendable, Equatable {
        let pokemon: PokemonSummaryRecord
        let condition: Condition?
        let evolvesTo: [Stage]
    }

    let summary: PokemonSummaryRecord
    let heightDecimeters: Int
    let weightHectograms: Int
    let baseExperience: Int?
    let types: [String]
    let abilities: [Ability]
    let stats: [Stat]
    let evolutionChain: Stage

    init(_ model: PokemonDetail) {
        summary = PokemonSummaryRecord(model.summary)
        heightDecimeters = model.heightDecimeters
        weightHectograms = model.weightHectograms
        baseExperience = model.baseExperience
        types = model.types.map(\.rawValue)
        abilities = model.abilities.map { Ability(name: $0.name, isHidden: $0.isHidden) }
        stats = model.stats.map { Stat(type: $0.type.rawValue, baseValue: $0.baseValue) }
        evolutionChain = Self.stage(model.evolutionChain)
    }

    var model: PokemonDetail {
        PokemonDetail(
            summary: summary.model,
            heightDecimeters: heightDecimeters,
            weightHectograms: weightHectograms,
            baseExperience: baseExperience,
            types: types.map(PokemonType.init(key:)),
            abilities: abilities.map { PokemonAbility(name: $0.name, isHidden: $0.isHidden) },
            stats: stats.map { PokemonStat(type: StatType(key: $0.type), baseValue: $0.baseValue) },
            evolutionChain: Self.model(evolutionChain)
        )
    }

    private static func stage(_ s: EvolutionStage) -> Stage {
        Stage(pokemon: PokemonSummaryRecord(s.pokemon),
              condition: s.condition.map { Condition(trigger: $0.trigger.rawValue, minLevel: $0.minLevel, item: $0.item) },
              evolvesTo: s.evolvesTo.map(stage))
    }

    private static func model(_ s: Stage) -> EvolutionStage {
        EvolutionStage(pokemon: s.pokemon.model,
                       condition: s.condition.map { EvolutionCondition(trigger: EvolutionTrigger(key: $0.trigger),
                                                                       minLevel: $0.minLevel, item: $0.item) },
                       evolvesTo: s.evolvesTo.map(model))
    }
}
