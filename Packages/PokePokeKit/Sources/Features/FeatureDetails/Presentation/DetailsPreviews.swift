import Foundation
import PokemonDomain
import SwiftUI

#Preview("Details") { DetailsPreviewSamples.content }
#Preview("Details dark") { DetailsPreviewSamples.content.preferredColorScheme(.dark) }

private enum DetailsPreviewSamples {
    static func summary(_ id: Int, _ name: String) -> PokemonSummary {
        let base = "https://dev.pokepoke-khang.duckdns.org/images"
        return PokemonSummary(
            id: id, name: name, imageURL: URL(string: "\(base)/artwork/\(id).png") ?? URL(fileURLWithPath: "/"),
            thumbnailURL: URL(string: "\(base)/thumb/\(id).png") ?? URL(fileURLWithPath: "/"))
    }

    static let detail = PokemonDetail(
        summary: summary(25, "pikachu"), heightDecimeters: 4, weightHectograms: 60, baseExperience: 112,
        types: [.electric],
        abilities: [
            PokemonAbility(name: "static", isHidden: false),
            PokemonAbility(name: "lightning-rod", isHidden: true),
        ],
        stats: [
            PokemonStat(type: .hp, baseValue: 35), PokemonStat(type: .attack, baseValue: 55),
            PokemonStat(type: .defense, baseValue: 40), PokemonStat(type: .specialAttack, baseValue: 50),
            PokemonStat(type: .specialDefense, baseValue: 50), PokemonStat(type: .speed, baseValue: 90),
        ],
        evolutionChain: EvolutionStage(
            pokemon: summary(172, "pichu"), condition: nil,
            evolvesTo: [
                EvolutionStage(
                    pokemon: summary(25, "pikachu"), condition: EvolutionCondition(trigger: .levelUp, minLevel: nil, item: nil),
                    evolvesTo: [
                        EvolutionStage(
                            pokemon: summary(26, "raichu"),
                            condition: EvolutionCondition(trigger: .useItem, minLevel: nil, item: "thunder-stone"),
                            evolvesTo: [])
                    ])
            ]))

    static var content: some View {
        NavigationStack { DetailsContent(detail: detail, isOffline: true, onSelectEvolution: { _ in }) }
    }
}
