import Localization
import SwiftUI

/// Trang Credit: số dư, phần nạp, lối vào lịch sử. Phần nạp thuộc tính năng thanh toán nên AppShell truyền vào.
public struct CreditView<TopUp: View>: View {
    @State private var viewModel: CreditViewModel

    /// Phần nạp đang bật: bật lên thì tải lại nó.
    let topUpEnabled: Bool
    let loadTopUp: () async -> Void
    let openHistory: () -> Void
    let topUp: TopUp

    public init(
        viewModel: CreditViewModel, topUpEnabled: Bool, loadTopUp: @escaping () async -> Void,
        openHistory: @escaping () -> Void, @ViewBuilder topUp: () -> TopUp
    ) {
        _viewModel = State(initialValue: viewModel)
        self.topUpEnabled = topUpEnabled
        self.loadTopUp = loadTopUp
        self.openHistory = openHistory
        self.topUp = topUp()
    }

    public var body: some View {
        CreditContent(
            showsBalance: viewModel.showsBalance, balance: viewModel.balance, isStale: viewModel.isBalanceStale,
            openHistory: openHistory
        ) {
            topUp
        }
        .refreshable {
            async let balance: Void = viewModel.start()
            await loadTopUp()
            await balance
        }
        .navigationTitle(L10n.string("credit_title"))
        .task(id: viewModel.showsBalance) { await viewModel.start() }
        .task(id: topUpEnabled) { await loadTopUp() }
    }
}
