import CreditDomain
import DesignSystem
import Localization
import SwiftUI
import Types

/// Lịch sử credit, đặt trong `List`: đang tải và lỗi chỉ chiếm phần của nó.
struct CreditHistorySection: View {
    let phase: CreditViewModel.Phase
    let items: [CreditEntry]
    let nextCursor: String?
    let loadMoreError: AppError?
    let reload: () -> Void
    let loadMore: () -> Void
    let retryLoadMore: () -> Void

    var body: some View {
        Section(L10n.string("credit_history_title")) {
            switch phase {
            case .loading:
                ProgressView().frame(maxWidth: .infinity)
            case .failed(let error):
                Text(verbatim: error.message).foregroundStyle(.secondary)
                Button(L10n.string("ui_retry"), action: reload)
                    .accessibilityIdentifier("credit_history_retry")
            case .loaded where items.isEmpty:
                Label {
                    Text(L10n.string("credit_history_empty"))
                } icon: {
                    PokeIconView(.credit)
                }
                .foregroundStyle(.secondary)
            case .loaded:
                ForEach(items) { CreditEntryRow(entry: $0) }
                if loadMoreError != nil {
                    LoadMoreFooter(isLoading: false, error: loadMoreError, retry: retryLoadMore)
                        .frame(maxWidth: .infinity)
                } else if let nextCursor {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .id(nextCursor)  // trang mới → view mới, onAppear chạy lại nếu vẫn nhìn thấy
                        .onAppear(perform: loadMore)
                }
            }
        }
    }
}
