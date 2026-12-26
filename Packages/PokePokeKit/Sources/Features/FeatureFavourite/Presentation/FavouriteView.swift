import DesignSystem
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
