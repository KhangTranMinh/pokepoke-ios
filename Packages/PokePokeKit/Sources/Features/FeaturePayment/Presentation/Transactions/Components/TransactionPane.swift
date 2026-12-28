import DesignSystem
import Localization
import SwiftUI

/// Một phần của lịch sử: đang tải, lỗi, rỗng hoặc danh sách.
struct TransactionPane: View {
    @Bindable var viewModel: TransactionsViewModel

    var body: some View {
        content
            .task { await viewModel.loadIfNeeded() }
            .errorAlert($viewModel.error)
    }

    @ViewBuilder private var content: some View {
        switch viewModel.phase {
        case .loading:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let error):
            ErrorView(error: error) { Task { await viewModel.load() } }
        case .loaded where viewModel.items.isEmpty:
            ScrollView {
                ContentUnavailableView {
                    Label {
                        Text(L10n.string("transactions_empty_\(viewModel.filter.rawValue)"))
                    } icon: {
                        PokeIconView(.transactions, size: 48)
                    }
                }
                .containerRelativeFrame(.vertical)
            }
            .refreshable { await viewModel.load() }
        case .loaded:
            TransactionList(
                items: viewModel.items, nextCursor: viewModel.nextCursor, loadMoreError: viewModel.loadMoreError,
                loadMore: { Task { await viewModel.loadMore() } },
                retry: { Task { await viewModel.retryLoadMore() } }
            )
            .refreshable { await viewModel.load() }
        }
    }
}
