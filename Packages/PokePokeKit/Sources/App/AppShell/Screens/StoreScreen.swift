import FeatureShop
import SwiftUI

/// Giữ ViewModel của màn nạp suốt đời màn (cùng lý do với `DetailsScreen`).
struct StoreScreen: View {
    @State private var viewModel: ShopViewModel
    private let openTransactions: () -> Void

    init(container: AppContainer) {
        _viewModel = State(initialValue: container.makeStoreViewModel())
        openTransactions = { container.router.push(.transactions) }
    }

    var body: some View { ShopView(viewModel: viewModel, openTransactions: openTransactions) }
}
