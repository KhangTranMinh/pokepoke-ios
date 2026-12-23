import Core
import DesignSystem
import Domain
import Localization
import SwiftUI

public struct FavouriteView: View {
    @Bindable var viewModel: FavouriteViewModel

    public init(viewModel: FavouriteViewModel) { self.viewModel = viewModel }

    public var body: some View {
        content
            .navigationTitle(L10n.string("favourite_title"))
            .errorAlert($viewModel.error)
    }

    @ViewBuilder private var content: some View {
        switch viewModel.content {
        case .loggedOut:
            FavouriteLoggedOutView(login: viewModel.login)
        case .loading:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let error):
            ErrorView(error: error) { Task { await viewModel.refresh() } }
        case .empty:
            ScrollView { FavouriteEmptyView().containerRelativeFrame(.vertical) }
                .refreshable { await viewModel.refresh() }
        case .items(let items):
            FavouriteList(
                items: items, isOffline: viewModel.isOffline,
                onSelect: viewModel.open, onRemove: { pokemon in Task { await viewModel.remove(pokemon) } }
            )
            .refreshable { await viewModel.refresh() }
        }
    }
}

/// Các view con dưới đây không biết ViewModel → preview được.
struct FavouriteLoggedOutView: View {
    let login: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label(L10n.string("favourite_login_title"), systemImage: "lock")
        } actions: {
            Button(L10n.string("favourite_login_action"), action: login)
                .pokeProminentButton()
                .accessibilityIdentifier("favourite_login")
        }
    }
}

struct FavouriteEmptyView: View {
    var body: some View {
        ContentUnavailableView(
            L10n.string("favourite_empty_title"), systemImage: "heart",
            description: Text(L10n.string("favourite_empty_message")))
    }
}

struct FavouriteList: View {
    let items: [PokemonSummary]
    let isOffline: Bool
    let onSelect: (PokemonSummary) -> Void
    let onRemove: (PokemonSummary) -> Void

    var body: some View {
        List {
            if isOffline {
                OfflineBanner().listRowSeparator(.hidden).listRowBackground(Color.clear)
            }
            ForEach(items, id: \.id) { item in
                Button {
                    onSelect(item)
                } label: {
                    HStack(spacing: 12) {
                        RemoteImage(url: item.thumbnailURL, size: 56)
                        VStack(alignment: .leading) {
                            Text(verbatim: PokemonFormat.displayName(item.name)).font(.headline)
                            Text(verbatim: PokemonFormat.displayId(item.id)).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("favourite_row_\(item.id)")
                .swipeActions {
                    Button(role: .destructive) {
                        onRemove(item)
                    } label: {
                        Label(L10n.string("favourite_remove"), systemImage: "trash")
                    }
                }
                .contextMenu {
                    Button(role: .destructive) {
                        onRemove(item)
                    } label: {
                        Label(L10n.string("favourite_remove"), systemImage: "trash")
                    }
                }
            }
        }
    }
}

private let previewItems = (1...4).map {
    PokemonSummary(
        id: $0, name: "pokemon-\($0)", imageURL: URL(fileURLWithPath: "/"),
        thumbnailURL: URL(string: "https://dev.pokepoke-khang.duckdns.org/images/thumb/\($0).png") ?? URL(fileURLWithPath: "/"))
}

#Preview("List") { FavouriteList(items: previewItems, isOffline: false, onSelect: { _ in }, onRemove: { _ in }) }
#Preview("List offline dark") {
    FavouriteList(items: previewItems, isOffline: true, onSelect: { _ in }, onRemove: { _ in }).preferredColorScheme(.dark)
}
#Preview("Logged out") { FavouriteLoggedOutView {} }
#Preview("Empty") { FavouriteEmptyView() }
