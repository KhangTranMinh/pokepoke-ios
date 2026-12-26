import DesignSystem
import ShopDomain
import SwiftUI
import Types

struct TransactionList: View {
    let items: [StoreTransaction]
    let nextCursor: String?
    let loadMoreError: AppError?
    let loadMore: () -> Void
    let retry: () -> Void

    var body: some View {
        List {
            SimulatedNotice()
            ForEach(items) { TransactionRow(item: $0) }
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
