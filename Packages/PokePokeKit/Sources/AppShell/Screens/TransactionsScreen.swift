import FeatureStore
import SwiftUI

/// Giữ ViewModel của lịch sử giao dịch suốt đời màn (cùng lý do với `DetailsScreen`).
struct TransactionsScreen: View {
    @State private var viewModel: TransactionsViewModel

    init(container: AppContainer) { _viewModel = State(initialValue: container.makeTransactionsViewModel()) }

    var body: some View { TransactionsView(viewModel: viewModel) }
}
