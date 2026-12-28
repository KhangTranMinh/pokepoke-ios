import DesignSystem
import Localization
import PokemonDomain
import SwiftUI

/// Chuỗi tiến hóa: nhiều nhánh xếp dọc.
struct EvolutionTree: View {
    let stage: EvolutionStage
    let showPokemon: (Int) -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button {
                showPokemon(stage.pokemon.id)
            } label: {
                VStack(spacing: 2) {
                    RemoteImage(url: stage.pokemon.thumbnailURL, size: 64)
                    Text(verbatim: PokemonFormat.displayName(stage.pokemon.name)).font(.caption).lineLimit(1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("chatbot_evolution_\(stage.pokemon.id)")
            if !stage.evolvesTo.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(stage.evolvesTo, id: \.pokemon.id) { child in
                        HStack(spacing: 8) {
                            VStack(spacing: 2) {
                                Image(systemName: "arrow.right")
                                if let condition = child.condition {
                                    Text(verbatim: Self.text(condition)).font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                            EvolutionTree(stage: child, showPokemon: showPokemon)
                        }
                    }
                }
            }
        }
    }

    /// Cùng text với Details (các Feature không phụ thuộc nhau).
    static func text(_ condition: EvolutionCondition) -> String {
        switch condition.trigger {
        case .levelUp:
            if let level = condition.minLevel { return L10n.string("details_evo_level", level) }
        case .useItem:
            if let item = condition.item {
                return L10n.string("details_evo_item", PokemonFormat.displayName(item))
            }
        case .trade: return L10n.string("details_evo_trade")
        case .other: break
        }
        return L10n.string("details_evo_other")
    }
}
