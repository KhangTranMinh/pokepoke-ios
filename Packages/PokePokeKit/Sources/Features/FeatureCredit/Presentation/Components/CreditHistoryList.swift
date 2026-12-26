import CreditDomain
import DesignSystem
import SwiftUI
import Types

struct CreditHistoryList: View {
    let items: [CreditEntry]
    let nextCursor: String?
    let loadMoreError: AppError?
    let loadMore: () -> Void
    let retry: () -> Void

    var body: some View {
        List {
            ForEach(items) { CreditEntryRow(entry: $0) }
            if loadMoreError != nil {
                LoadMoreFooter(isLoading: false, error: loadMoreError, retry: retry).frame(maxWidth: .infinity)
            } else if let nextCursor {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .id(nextCursor)  // trang mới → view mới, onAppear chạy lại nếu vẫn nhìn thấy
                    .onAppear(perform: loadMore)
            }
        }
        .frame(maxWidth: 700)
        .frame(maxWidth: .infinity)
    }
}
