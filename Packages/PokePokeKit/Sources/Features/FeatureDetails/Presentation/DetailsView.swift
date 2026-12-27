import DesignSystem
import Localization
import PokemonDomain
import SwiftUI

public struct DetailsView: View {
    @State private var viewModel: DetailsViewModel

    public init(viewModel: DetailsViewModel) { _viewModel = State(initialValue: viewModel) }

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
