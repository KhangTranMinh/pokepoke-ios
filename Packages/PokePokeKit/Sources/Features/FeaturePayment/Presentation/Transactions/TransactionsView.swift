import DesignSystem
import Localization
import PaymentDomain
import SwiftUI

public struct TransactionsView: View {
    /// Mỗi phần một danh sách, con trỏ và trạng thái riêng; đổi phần không tải lại.
    @State private var topUps: TransactionsViewModel
    @State private var plans: TransactionsViewModel
    @State private var selected = TransactionFilter.topup

    public init(makeViewModel: (TransactionFilter) -> TransactionsViewModel) {
        _topUps = State(initialValue: makeViewModel(.topup))
        _plans = State(initialValue: makeViewModel(.subscription))
    }

    public var body: some View {
        TransactionPane(viewModel: selected == .topup ? topUps : plans)
            .id(selected)
            .safeAreaInset(edge: .top, spacing: 0) { TransactionFilterPicker(selected: $selected) }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(L10n.string("transactions_title"))
            .modifier(SimulatedSubtitle())
    }
}
