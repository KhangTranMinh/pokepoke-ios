import FeatureCredit
import FeatureShop
import SwiftUI

/// Trang Credit ghép từ hai tính năng: số dư và lịch sử (`FeatureCredit`), phần nạp (`FeatureShop`).
struct CreditPage: View {
    @State private var credit: CreditViewModel
    @State private var topUp: TopUpViewModel

    init(credit: CreditViewModel, topUp: TopUpViewModel) {
        _credit = State(initialValue: credit)
        _topUp = State(initialValue: topUp)
    }

    var body: some View {
        CreditView(
            viewModel: credit, topUpEnabled: topUp.showsPacks, succeededPaymentId: topUp.succeededPaymentId,
            loadTopUp: { await topUp.start() }
        ) {
            TopUpSections(viewModel: topUp)
        }
        .modifier(SimulatedSubtitle(isShown: topUp.isShown))
    }
}
