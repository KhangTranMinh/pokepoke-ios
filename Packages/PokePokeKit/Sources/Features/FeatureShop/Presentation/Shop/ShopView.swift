import DesignSystem
import Localization
import SwiftUI

public struct ShopView: View {
    @State private var viewModel: ShopViewModel
    let openTransactions: () -> Void

    public init(viewModel: ShopViewModel, openTransactions: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.openTransactions = openTransactions
    }

    public var body: some View {
        content
            .navigationTitle(L10n.string("store_title"))
            .task { await viewModel.start() }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.phase {
        case .loading where viewModel.payments.pending == nil && viewModel.payments.result == nil:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let error) where viewModel.payments.pending == nil && viewModel.payments.result == nil:
            ErrorView(error: error) { Task { await viewModel.load() } }
        default:
            let payments = viewModel.payments
            ShopContent(
                state: .init(
                    balance: viewModel.balance, packs: viewModel.packs, phase: viewModel.phase,
                    pending: payments.pending, latest: payments.latest, result: payments.result,
                    buyingProductId: payments.buyingProductId, failure: payments.purchaseFailure,
                    isChecking: payments.isChecking, checkFailed: payments.checkFailed, canPurchase: payments.canPurchase),
                actions: .init(
                    purchase: { pack in Task { await viewModel.purchase(pack) } },
                    retryPurchase: { Task { await payments.retryPurchase() } },
                    continuePayment: { payments.openPage() },
                    check: { Task { await payments.refresh() } },
                    dismissResult: { payments.dismissResult() },
                    reload: { Task { await viewModel.load() } },
                    openTransactions: openTransactions)
            )
            .refreshable { await viewModel.start() }
        }
    }
}
