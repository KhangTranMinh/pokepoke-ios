import Foundation
import PokemonDomain
import Testing

@testable import PokemonData

@Test("detail record round-trips through JSON, unknown keys stay unknown")
func detailRoundTrip() throws {
    let url = try #require(URL(string: "https://dev.pokepoke-khang.duckdns.org/images/thumb/1.png"))
    let s = PokemonSummary(id: 1, name: "bulbasaur", imageURL: url, thumbnailURL: url)
    let s2 = PokemonSummary(id: 2, name: "ivysaur", imageURL: url, thumbnailURL: url)
    let detail = PokemonDetail(
        summary: s, heightDecimeters: 7, weightHectograms: 69, baseExperience: nil,
        types: [.grass, .unknown], abilities: [PokemonAbility(name: "overgrow", isHidden: false)],
        stats: [PokemonStat(type: .specialAttack, baseValue: 65)],
        evolutionChain: EvolutionStage(
            pokemon: s, condition: nil,
            evolvesTo: [
                EvolutionStage(pokemon: s2, condition: EvolutionCondition(trigger: .levelUp, minLevel: 16, item: nil), evolvesTo: [])
            ]))
    let decoded = try JSONDecoder().decode(PokemonDetailRecord.self, from: JSONEncoder().encode(PokemonDetailRecord(detail)))
    #expect(decoded.model == detail)
}
