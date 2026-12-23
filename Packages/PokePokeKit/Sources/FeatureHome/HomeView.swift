import DesignSystem
import Domain
import Localization
import SwiftUI

public struct HomeView: View {
    @Bindable var viewModel: HomeViewModel

    public init(viewModel: HomeViewModel) { self.viewModel = viewModel }

    public var body: some View {
        content
            .navigationTitle(L10n.string("home_tab"))
            .searchable(text: $viewModel.query, prompt: L10n.string("home_search_hint"))
            .onSubmit(of: .search) { Task { await viewModel.submitSearch() } }
            .task { await viewModel.loadIfNeeded() }
            .errorAlert($viewModel.error)
    }

    @ViewBuilder private var content: some View {
        switch viewModel.search {
        case .idle:
            list
        case .searching:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .results(let results, let offline):
            ScrollView {
                if offline { OfflineBanner().padding(.horizontal) }
                PokemonGrid(items: results, onSelect: viewModel.open)
            }
        case .notFound(let query):
            ContentUnavailableView(L10n.string("home_search_not_found", query), systemImage: "magnifyingglass")
        case .failed(let error):
            ErrorView(error: error) { Task { await viewModel.submitSearch() } }
        }
    }

    @ViewBuilder private var list: some View {
        switch viewModel.phase {
        case .loading where viewModel.items.isEmpty:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let error) where viewModel.items.isEmpty:
            ErrorView(error: error) { Task { await viewModel.reload() } }
        default:
            ScrollView {
                if viewModel.isOffline { OfflineBanner().padding(.horizontal) }
                PokemonGrid(items: viewModel.items, onSelect: viewModel.open) { item in
                    Task { await viewModel.itemAppeared(item) }
                }
                LoadMoreFooter(isLoading: viewModel.isLoadingMore, error: viewModel.loadMoreError) {
                    Task { await viewModel.retryLoadMore() }
                }
            }
            .refreshable { await viewModel.refresh() }
        }
    }
}

/// Lưới card, không biết ViewModel → preview được.
struct PokemonGrid: View {
    let items: [PokemonSummary]
    let onSelect: (PokemonSummary) -> Void
    var onAppear: (PokemonSummary) -> Void = { _ in }
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LazyVGrid(columns: typeSize.isAccessibilitySize ? pokemonGridColumnsLargeText : pokemonGridColumns, spacing: 12) {
            ForEach(items, id: \.id) { item in
                Button {
                    onSelect(item)
                } label: {
                    PokemonCard(
                        title: PokemonFormat.displayName(item.name), overline: PokemonFormat.displayId(item.id),
                        imageURL: item.thumbnailURL)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("pokemon_card_\(item.id)")
                .onAppear { onAppear(item) }
            }
        }
        .padding()
    }
}

#Preview("Grid") {
    PokemonGrid(
        items: (1...6).map {
            PokemonSummary(
                id: $0, name: "pokemon-\($0)",
                imageURL: URL(fileURLWithPath: "/"),
                thumbnailURL: URL(string: "https://dev.pokepoke-khang.duckdns.org/images/thumb/\($0).png") ?? URL(fileURLWithPath: "/"))
        }, onSelect: { _ in })
}
