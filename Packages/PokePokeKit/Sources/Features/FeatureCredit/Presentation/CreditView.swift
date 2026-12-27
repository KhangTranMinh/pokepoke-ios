import Localization
import SwiftUI

/// Trang Credit: số dư, phần nạp, lịch sử. Phần nạp thuộc tính năng thanh toán nên AppShell truyền vào.
public struct CreditView<TopUp: View>: View {
    @State private var viewModel: CreditViewModel

    /// Phần nạp đang bật: bật lên thì tải lại nó.
    let topUpEnabled: Bool
    /// Đổi giá trị = vừa nạp xong: tải lại lịch sử.
    let succeededPaymentId: String?
    let loadTopUp: () async -> Void
    let topUp: TopUp

    public init(
        viewModel: CreditViewModel, topUpEnabled: Bool, succeededPaymentId: String?,
        loadTopUp: @escaping () async -> Void, @ViewBuilder topUp: () -> TopUp
    ) {
        _viewModel = State(initialValue: viewModel)
        self.topUpEnabled = topUpEnabled
        self.succeededPaymentId = succeededPaymentId
        self.loadTopUp = loadTopUp
        self.topUp = topUp()
    }

    public var body: some View {
        CreditContent(
            state: .init(
                showsBalance: viewModel.showsBalance, balance: viewModel.balance, isStale: viewModel.isBalanceStale,
                phase: viewModel.phase, items: viewModel.items, nextCursor: viewModel.nextCursor,
                loadMoreError: viewModel.loadMoreError),
            actions: .init(
                reloadHistory: { Task { await viewModel.load() } },
                loadMore: { Task { await viewModel.loadMore() } },
                retryLoadMore: { Task { await viewModel.retryLoadMore() } })
        ) {
            topUp
        }
        .refreshable {
            async let history: Void = viewModel.start()
            await loadTopUp()
            await history
        }
        .navigationTitle(L10n.string("credit_title"))
        .task(id: viewModel.showsBalance) { await viewModel.start() }
        .task(id: topUpEnabled) { await loadTopUp() }
        .onChange(of: succeededPaymentId) { _, id in
            guard id != nil, viewModel.showsBalance else { return }
            Task { await viewModel.load() }
        }
        .errorAlert($viewModel.error)
    }
}
