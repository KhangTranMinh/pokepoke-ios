import DesignSystem
import Localization
import SwiftUI

public struct TransactionsView: View {
    @State private var viewModel: TransactionsViewModel

    public init(viewModel: TransactionsViewModel) { _viewModel = State(initialValue: viewModel) }

    public var body: some View {
        content
            .navigationTitle(L10n.string("transactions_title"))
            .task { await viewModel.load() }
            .errorAlert($viewModel.error)
    }

    @ViewBuilder private var content: some View {
        switch viewModel.phase {
        case .loading:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let error):
            ErrorView(error: error) { Task { await viewModel.load() } }
        case .loaded:
            if viewModel.items.isEmpty {
                ScrollView {
                    VStack {
                        ContentUnavailableView(
                            L10n.string("transactions_empty"), systemImage: "list.bullet.rectangle")
                        SimulatedNotice()
                    }
                    .padding()
                    .containerRelativeFrame(.vertical)
                }
                .refreshable { await viewModel.load() }
            } else {
                TransactionList(
                    items: viewModel.items, nextCursor: viewModel.nextCursor,
                    loadMoreError: viewModel.loadMoreError,
                    loadMore: { Task { await viewModel.loadMore() } },
                    retry: { Task { await viewModel.retryLoadMore() } }
                )
                .refreshable { await viewModel.load() }
            }
        }
    }
}
