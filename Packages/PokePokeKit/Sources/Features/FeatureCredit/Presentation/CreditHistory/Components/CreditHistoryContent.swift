import CreditDomain
import DesignSystem
import Localization
import SwiftUI
import Types

/// Không biết ViewModel → preview được.
struct CreditHistoryContent: View {
    let phase: CreditHistoryViewModel.Phase
    let items: [CreditEntry]
    var nextCursor: String?
    var loadMoreError: AppError?
    var reload: () async -> Void = {}
    var loadMore: () -> Void = {}
    var retryLoadMore: () -> Void = {}

    var body: some View {
        switch phase {
        case .loading:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let error):
            ErrorView(error: error) { Task { await reload() } }
        case .loaded where items.isEmpty:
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
            .refreshable { await reload() }
        case .loaded:
            List {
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
            .refreshable { await reload() }
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
    }
}
