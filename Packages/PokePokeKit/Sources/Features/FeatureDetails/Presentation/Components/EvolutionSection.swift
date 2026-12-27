import DesignSystem
import Localization
import PokemonDomain
import SwiftUI
import Types

struct EvolutionSection: View {
    let detail: PokemonDetail
    let onSelect: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle("details_section_evolution")
            if detail.evolutionChain.evolvesTo.isEmpty {
                Text(L10n.string("details_no_evolution")).foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    EvolutionNode(stage: detail.evolutionChain, currentId: detail.summary.id, onSelect: onSelect)
                }
            }
        }
    }
}

/// Một stage + các nhánh con (đệ quy): nhiều nhánh xếp dọc, mỗi nhánh `arrow.right` + điều kiện.
struct EvolutionNode: View {
    let stage: EvolutionStage
    let currentId: Int
    let onSelect: (Int) -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            button
            if !stage.evolvesTo.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(stage.evolvesTo, id: \.pokemon.id) { child in
                        HStack(spacing: 8) {
                            VStack(spacing: 2) {
                                Image(systemName: "arrow.right")
                                if let condition = child.condition {
                                    Text(verbatim: evolutionText(condition)).font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                            EvolutionNode(stage: child, currentId: currentId, onSelect: onSelect)
                        }
                    }
                }
            }
        }
    }

    private var button: some View {
        let isCurrent = stage.pokemon.id == currentId
        return Button {
            onSelect(stage.pokemon.id)
        } label: {
            VStack(spacing: 2) {
                RemoteImage(url: stage.pokemon.thumbnailURL, size: 64)
                Text(verbatim: PokemonFormat.displayName(stage.pokemon.name)).font(.caption).lineLimit(1)
            }
            .padding(6)
            .overlay { RoundedRectangle(cornerRadius: 12).stroke(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), lineWidth: 2) }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("evolution_\(stage.pokemon.id)")
    }
}

/// Điều kiện tiến hóa → text ngắn (contracts: level / item / trade / khác).
func evolutionText(_ condition: EvolutionCondition) -> String {
    switch condition.trigger {
    case .levelUp:
        if let level = condition.minLevel { return L10n.string("details_evo_level", level) }
        return L10n.string("details_evo_other")
    case .useItem:
        if let item = condition.item { return L10n.string("details_evo_item", PokemonFormat.displayName(item)) }
        return L10n.string("details_evo_other")
    case .trade: return L10n.string("details_evo_trade")
    case .other: return L10n.string("details_evo_other")
    }
}
