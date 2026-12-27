import DesignSystem
import Localization
import SwiftUI

public struct ShopView: View {
    @State private var viewModel: ShopViewModel
    let openTransactions: () -> Void
    let openSubscription: () -> Void

    public init(
        viewModel: ShopViewModel, openTransactions: @escaping () -> Void, openSubscription: @escaping () -> Void
    ) {
        _viewModel = State(initialValue: viewModel)
        self.openTransactions = openTransactions
        self.openSubscription = openSubscription
    }

    public var body: some View {
        content
            .navigationTitle(L10n.string("shop_title"))
            .modifier(SimulatedSubtitle())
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
                    payment: .init(payments), showsSubscription: viewModel.showsSubscription),
                actions: .init(
                    purchase: { pack in Task { await viewModel.purchase(pack) } },
                    payment: .init(payments, retryPurchase: { Task { await payments.retryPurchase() } }),
                    openSubscription: openSubscription,
                    reload: { Task { await viewModel.load() } },
                    openTransactions: openTransactions)
            )
            .refreshable { await viewModel.start() }
        }
    }
}
