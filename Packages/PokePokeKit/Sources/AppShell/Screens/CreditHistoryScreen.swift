import FeatureCredit
import SwiftUI

/// Giữ ViewModel của lịch sử credit suốt đời màn (cùng lý do với `DetailsScreen`).
struct CreditHistoryScreen: View {
    @State private var viewModel: CreditHistoryViewModel

    private let openTransactions: () -> Void

    init(container: AppContainer) {
        _viewModel = State(initialValue: container.makeCreditHistoryViewModel())
        openTransactions = { container.router.push(.transactions) }
    }

    var body: some View { CreditHistoryView(viewModel: viewModel, openTransactions: openTransactions) }
}
