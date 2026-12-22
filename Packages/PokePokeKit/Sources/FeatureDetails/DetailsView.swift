import Core
import DesignSystem
import Domain
import Localization
import SwiftUI

public struct DetailsView: View {
    @Bindable var viewModel: DetailsViewModel

    public init(viewModel: DetailsViewModel) { self.viewModel = viewModel }

    public var body: some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if viewModel.showsFavouriteButton {
                    ToolbarItem(placement: .primaryAction) {
                        Button { Task { await viewModel.toggleFavourite() } } label: {
                            Image(systemName: viewModel.isFavourite ? "heart.fill" : "heart")
                        }
                        .accessibilityLabel(L10n.string(viewModel.isFavourite ? "details_remove_favourite" : "details_add_favourite"))
                        .accessibilityIdentifier("details_favourite")
                    }
                }
            }
            .overlay(alignment: .bottom) {
                if let toast = viewModel.toast {
                    Text(verbatim: toast)
                        .font(.subheadline)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.regularMaterial, in: Capsule())
                        .padding(.bottom, 24)
                        .transition(.move(edge: .bottom))
                        .accessibilityIdentifier("details_toast")
                }
            }
            .animation(.default, value: viewModel.toast)
            .task(id: viewModel.toast) {
                guard viewModel.toast != nil else { return }
                try? await Task.sleep(for: .seconds(2))
                viewModel.toast = nil
            }
            .sensoryFeedback(.success, trigger: viewModel.isFavourite)
            .task { await viewModel.loadIfNeeded() }
            .errorAlert($viewModel.error)
    }

    private var title: String {
        if case .loaded(let detail) = viewModel.phase { return PokemonFormat.displayName(detail.summary.name) }
        return ""
    }

    @ViewBuilder private var content: some View {
        switch viewModel.phase {
        case .loading:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let error):
            ErrorView(error: error) { Task { await viewModel.reload() } }
        case .loaded(let detail):
            DetailsContent(detail: detail, isOffline: viewModel.isOffline, onSelectEvolution: viewModel.openEvolution)
        }
    }
}

/// Nội dung đã tải xong, không biết ViewModel → preview được.
struct DetailsContent: View {
    let detail: PokemonDetail
    let isOffline: Bool
    let onSelectEvolution: (Int) -> Void
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ScrollView {
            if isOffline { OfflineBanner().padding(.horizontal) }
            DetailsHeader(detail: detail)
            Group {
                if sizeClass == .regular {
                    Grid(alignment: .topLeading, horizontalSpacing: 24, verticalSpacing: 24) {
                        GridRow {
                            VStack(alignment: .leading, spacing: 24) {
                                AboutSection(detail: detail)
                                AbilitiesSection(abilities: detail.abilities)
                            }
                            StatsSection(stats: detail.stats)
                        }
                        GridRow { EvolutionSection(detail: detail, onSelect: onSelectEvolution).gridCellColumns(2) }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 24) {
                        AboutSection(detail: detail)
                        AbilitiesSection(abilities: detail.abilities)
                        StatsSection(stats: detail.stats)
                        EvolutionSection(detail: detail, onSelect: onSelectEvolution)
                    }
                }
            }
            .padding()
            .frame(maxWidth: 800)
        }
    }
}

struct DetailsHeader: View {
    let detail: PokemonDetail

    var body: some View {
        VStack(spacing: 8) {
            RemoteImage(url: detail.summary.imageURL, size: 220)
            Text(verbatim: PokemonFormat.displayId(detail.summary.id)).font(.subheadline).foregroundStyle(.secondary)
            Text(verbatim: PokemonFormat.displayName(detail.summary.name)).font(.title.bold())
            HStack {
                ForEach(detail.types, id: \.self) { type in
                    TypeChip(L10n.string("details_type_\(type.rawValue)"), background: type.color, foreground: type.chipTextColor)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background((detail.types.first ?? .unknown).color.opacity(0.2),
                    in: UnevenRoundedRectangle(bottomLeadingRadius: 28, bottomTrailingRadius: 28))
    }
}

private struct SectionTitle: View {
    let key: String
    init(_ key: String) { self.key = key }
    var body: some View { Text(L10n.string(key)).font(.headline) }
}

struct AboutSection: View {
    let detail: PokemonDetail

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle("details_section_about")
            HStack {
                fact("details_height", heightText(decimeters: detail.heightDecimeters))
                fact("details_weight", weightText(hectograms: detail.weightHectograms))
                fact("details_base_exp", detail.baseExperience.map { String($0) } ?? L10n.string("details_value_none"))
            }
        }
    }

    private func fact(_ labelKey: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: value).font(.headline)
            Text(L10n.string(labelKey)).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct AbilitiesSection: View {
    let abilities: [PokemonAbility]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle("details_section_abilities")
            ForEach(abilities, id: \.name) { ability in
                HStack {
                    Text(verbatim: PokemonFormat.displayName(ability.name))
                    if ability.isHidden {
                        TypeChip(L10n.string("details_hidden_ability"), background: .secondary, foreground: .white)
                    }
                }
            }
        }
    }
}

struct StatsSection: View {
    let stats: [PokemonStat]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle("details_section_stats")
            ForEach(stats, id: \.type) { stat in
                let name = L10n.string("details_stat_\(stat.type.rawValue.replacing("-", with: "_"))")
                let bar = ProgressView(value: min(Double(stat.baseValue), 255), total: 255)
                if typeSize.isAccessibilitySize {
                    // Cột rộng cố định không đủ cho chữ cỡ accessibility → tên + số một hàng, thanh bên dưới.
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(name).font(.subheadline)
                            Spacer()
                            Text(verbatim: String(stat.baseValue)).font(.subheadline.monospacedDigit())
                        }
                        bar
                    }
                } else {
                    HStack {
                        Text(name).font(.subheadline).frame(width: 110, alignment: .leading)
                        Text(verbatim: String(stat.baseValue)).font(.subheadline.monospacedDigit()).frame(width: 36, alignment: .trailing)
                        bar
                    }
                }
            }
        }
    }
}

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
        return Button { onSelect(stage.pokemon.id) } label: {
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

func heightText(decimeters: Int) -> String { L10n.string("details_height_value", Double(decimeters) / 10) }
func weightText(hectograms: Int) -> String { L10n.string("details_weight_value", Double(hectograms) / 10) }

#Preview("Details") { DetailsPreviewSamples.content }
#Preview("Details dark") { DetailsPreviewSamples.content.preferredColorScheme(.dark) }

private enum DetailsPreviewSamples {
    static func summary(_ id: Int, _ name: String) -> PokemonSummary {
        let base = "https://pokepoke-dev.duckdns.org/images"
        return PokemonSummary(id: id, name: name, imageURL: URL(string: "\(base)/artwork/\(id).png") ?? URL(fileURLWithPath: "/"),
                              thumbnailURL: URL(string: "\(base)/thumb/\(id).png") ?? URL(fileURLWithPath: "/"))
    }

    static let detail = PokemonDetail(
        summary: summary(25, "pikachu"), heightDecimeters: 4, weightHectograms: 60, baseExperience: 112,
        types: [.electric], abilities: [PokemonAbility(name: "static", isHidden: false),
                                        PokemonAbility(name: "lightning-rod", isHidden: true)],
        stats: [PokemonStat(type: .hp, baseValue: 35), PokemonStat(type: .attack, baseValue: 55),
                PokemonStat(type: .defense, baseValue: 40), PokemonStat(type: .specialAttack, baseValue: 50),
                PokemonStat(type: .specialDefense, baseValue: 50), PokemonStat(type: .speed, baseValue: 90)],
        evolutionChain: EvolutionStage(
            pokemon: summary(172, "pichu"), condition: nil,
            evolvesTo: [EvolutionStage(
                pokemon: summary(25, "pikachu"), condition: EvolutionCondition(trigger: .levelUp, minLevel: nil, item: nil),
                evolvesTo: [EvolutionStage(pokemon: summary(26, "raichu"),
                                           condition: EvolutionCondition(trigger: .useItem, minLevel: nil, item: "thunder-stone"),
                                           evolvesTo: [])])]))

    static var content: some View {
        NavigationStack { DetailsContent(detail: detail, isOffline: true, onSelectEvolution: { _ in }) }
    }
}
