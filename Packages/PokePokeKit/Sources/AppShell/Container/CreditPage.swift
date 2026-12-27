import FeatureCredit
import FeaturePayment
import SwiftUI

/// Trang Credit ghép từ hai tính năng: số dư và lối vào lịch sử (`FeatureCredit`), phần nạp (`FeaturePayment`).
struct CreditPage: View {
    @State private var credit: CreditViewModel
    @State private var topUp: TopUpViewModel

    let openHistory: () -> Void

    init(credit: CreditViewModel, topUp: TopUpViewModel, openHistory: @escaping () -> Void) {
        self.openHistory = openHistory
        _credit = State(initialValue: credit)
        _topUp = State(initialValue: topUp)
    }

    var body: some View {
        CreditView(
            viewModel: credit, topUpEnabled: topUp.showsPacks, loadTopUp: { await topUp.start() },
            openHistory: openHistory
        ) {
            TopUpSections(viewModel: topUp)
        }
        .modifier(SimulatedSubtitle(isShown: topUp.isShown))
    }
}
