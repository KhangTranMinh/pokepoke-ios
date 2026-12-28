import DesignSystem
import Localization
import SwiftUI

public struct CreditHistoryView: View {
    @State private var viewModel: CreditHistoryViewModel

    public init(viewModel: CreditHistoryViewModel) { _viewModel = State(initialValue: viewModel) }

    public var body: some View {
        CreditHistoryContent(
            phase: viewModel.phase, items: viewModel.items, nextCursor: viewModel.nextCursor,
            loadMoreError: viewModel.loadMoreError,
            reload: { await viewModel.load() },
            loadMore: { Task { await viewModel.loadMore() } },
            retryLoadMore: { Task { await viewModel.retryLoadMore() } }
        )
        .background(Color(.systemGroupedBackground))  // cả lúc rỗng / lỗi
        .navigationTitle(L10n.string("credit_history_title"))
        .task { await viewModel.load() }
        .errorAlert($viewModel.error)
    }
}
