import DesignSystem
import Localization
import PokemonDomain
import SwiftUI

/// Sheet chọn avatar; `pick(nil)` = dùng chữ cái đầu của tên.
public struct AvatarPickerView: View {
    @State private var viewModel: AvatarPickerViewModel
    let pick: (Int?) -> Void
    let cancel: () -> Void

    public init(viewModel: AvatarPickerViewModel, pick: @escaping (Int?) -> Void, cancel: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.pick = pick
        self.cancel = cancel
    }

    public var body: some View {
        NavigationStack {
            content
                .navigationTitle(L10n.string("appearance_pick_avatar"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(L10n.string("designsystem_cancel"), action: cancel)
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button(L10n.string("appearance_no_avatar")) { pick(nil) }
                            .accessibilityIdentifier("appearance_no_avatar")
                    }
                }
                .searchable(text: $viewModel.query, prompt: L10n.string("home_search_placeholder"))
                .onSubmit(of: .search) { Task { await viewModel.search() } }
                .task { await viewModel.load() }
                .errorAlert($viewModel.searchError)
        }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.phase {
        case .loading where viewModel.results == nil:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let error) where viewModel.results == nil:
            ErrorView(error: error) { Task { await viewModel.load() } }
        default:
            AvatarGrid(
                items: viewModel.shown, loadMoreError: viewModel.results == nil ? viewModel.loadMoreError : nil,
                appeared: { item in Task { await viewModel.itemAppeared(item) } },
                retry: { Task { await viewModel.retryLoadMore() } }, pick: { pick($0) })
        }
    }
}
