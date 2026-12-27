import ChatbotDomain
import Localization
import PokemonDomain
import SwiftUI

/// Hai Pokémon cạnh nhau, không tô con nào hơn. Chữ cỡ accessibility: xếp dọc.
struct CompareBubble: View {
    let left: ChatbotCompareSide
    let right: ChatbotCompareSide
    let showPokemon: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    struct Row: Identifiable {
        let id: String
        let left: String
        let right: String
    }

    var rows: [Row] {
        func value(_ side: ChatbotCompareSide, _ type: StatType) -> String {
            side.stats.first { $0.type == type }.map { String($0.baseValue) } ?? L10n.string("details_value_none")
        }
        var rows = left.stats.map {
            Row(id: statName($0.type), left: String($0.baseValue), right: value(right, $0.type))
        }
        rows.append(Row(id: L10n.string("chatbot_total"), left: String(left.total), right: String(right.total)))
        rows.append(
            Row(
                id: L10n.string("details_height"), left: height(left.heightDecimeters),
                right: height(right.heightDecimeters)))
        rows.append(
            Row(
                id: L10n.string("details_weight"), left: weight(left.weightHectograms),
                right: weight(right.weightHectograms)))
        return rows
    }

    private func height(_ value: Int) -> String { L10n.string("details_height_value", Double(value) / 10) }
    private func weight(_ value: Int) -> String { L10n.string("details_weight_value", Double(value) / 10) }

    private func name(_ side: ChatbotCompareSide) -> String { PokemonFormat.displayName(side.pokemon.summary.name) }

    var body: some View {
        VStack(spacing: 8) {
            if typeSize.isAccessibilitySize {
                PokemonTile(pokemon: left.pokemon, showPokemon: showPokemon)
                PokemonTile(pokemon: right.pokemon, showPokemon: showPokemon)
            } else {
                HStack(alignment: .top) {
                    PokemonTile(pokemon: left.pokemon, showPokemon: showPokemon).frame(maxWidth: .infinity)
                    PokemonTile(pokemon: right.pokemon, showPokemon: showPokemon).frame(maxWidth: .infinity)
                }
            }
            ForEach(rows) { row in
                Divider()
                VStack(spacing: 2) {
                    Text(verbatim: row.id).font(.caption).foregroundStyle(.secondary)
                    if typeSize.isAccessibilitySize {
                        Text(verbatim: "\(name(left)): \(row.left)")
                        Text(verbatim: "\(name(right)): \(row.right)")
                    } else {
                        HStack {
                            Text(verbatim: row.left).frame(maxWidth: .infinity)
                            Text(verbatim: row.right).frame(maxWidth: .infinity)
                        }
                    }
                }
                .font(.subheadline.monospacedDigit())
                .multilineTextAlignment(.center)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(row.id): \(name(left)) \(row.left), \(name(right)) \(row.right)")
            }
        }
        .frame(maxWidth: 420)
        .chatbotCard()
    }
}
