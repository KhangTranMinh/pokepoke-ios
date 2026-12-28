import ChatbotDomain
import Localization
import PokemonDomain
import SwiftUI

struct StatsBubble: View {
    let pokemon: ChatbotPokemon
    let stats: [PokemonStat]
    let total: Int
    let showPokemon: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            PokemonRow(pokemon: pokemon, showPokemon: showPokemon)
            ForEach(stats, id: \.type) { stat in
                VStack(spacing: 2) {
                    valueRow(statName(stat.type), stat.baseValue)
                    ProgressView(value: min(Double(stat.baseValue), 255), total: 255).accessibilityHidden(true)
                }
                .accessibilityElement(children: .combine)
            }
            valueRow(L10n.string("chatbot_total"), total).bold().accessibilityElement(children: .combine)
        }
        .frame(maxWidth: 420)
        .chatbotCard()
    }

    private func valueRow(_ name: String, _ value: Int) -> some View {
        HStack {
            Text(verbatim: name)
            Spacer()
            Text(verbatim: String(value)).monospacedDigit()
        }
        .font(.subheadline)
    }
}
