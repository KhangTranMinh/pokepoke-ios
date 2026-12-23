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
                        Button {
                            Task { await viewModel.toggleFavourite() }
                        } label: {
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
