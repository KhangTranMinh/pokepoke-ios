import FeatureStore
import SwiftUI

/// Giữ ViewModel của màn nạp suốt đời màn (cùng lý do với `DetailsScreen`).
struct StoreScreen: View {
    @State private var viewModel: StoreViewModel
    private let openTransactions: () -> Void

    init(container: AppContainer) {
        _viewModel = State(initialValue: container.makeStoreViewModel())
        openTransactions = { container.router.push(.transactions) }
    }

    var body: some View { StoreView(viewModel: viewModel, openTransactions: openTransactions) }
}
