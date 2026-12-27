import DesignSystem
import Localization
import SwiftUI

public struct CreditHistoryView: View {
    @State private var viewModel: CreditHistoryViewModel

    let openTransactions: () -> Void

    public init(viewModel: CreditHistoryViewModel, openTransactions: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.openTransactions = openTransactions
    }

    public var body: some View {
        content
            .navigationTitle(L10n.string("credit_history_title"))
            // Lịch sử giao dịch đọc được cả khi cờ nạp tắt (api.md §13.4) nên có lối vào ở đây.
            .toolbar {
                Button(action: openTransactions) {
                    Label {
                        Text(L10n.string("transactions_title"))
                    } icon: {
                        PokeIconView(.transactions)
                    }
                }
                .accessibilityIdentifier("credit_history_transactions")
            }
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
                    ContentUnavailableView {
                        Label {
                            Text(L10n.string("credit_history_empty"))
                        } icon: {
                            PokeIconView(.credit, size: 48)
                        }
                    }
                    .containerRelativeFrame(.vertical)
                }
                .refreshable { await viewModel.load() }
            } else {
                CreditHistoryList(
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
