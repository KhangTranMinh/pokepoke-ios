import DesignSystem
import Localization
import SwiftUI

public struct SubscriptionView: View {
    @State private var viewModel: SubscriptionViewModel
    let openTransactions: () -> Void
    @Environment(\.scenePhase) private var scenePhase

    public init(viewModel: SubscriptionViewModel, openTransactions: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.openTransactions = openTransactions
    }

    public var body: some View {
        content
            .navigationTitle(L10n.string("subscription_title"))
            .modifier(SimulatedSubtitle())
            .task { await viewModel.start() }
            .task(id: viewModel.subscription) { await viewModel.followDeadline() }
            .onChange(of: viewModel.payments.result) { _, _ in Task { await viewModel.paymentFinished() } }
            .onChange(of: scenePhase) { old, phase in
                if phase == .active, old == .background { Task { await viewModel.load() } }
            }
            .errorAlert($viewModel.error)
    }

    @ViewBuilder private var content: some View {
        let payments = viewModel.payments
        let hasPayment = payments.pending != nil || payments.result != nil
        switch viewModel.phase {
        case .loading where !hasPayment:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let error) where !hasPayment:
            ErrorView(error: error) { Task { await viewModel.load() } }
        default:
            SubscriptionContent(
                state: .init(
                    phase: viewModel.phase, subscription: viewModel.subscription, offers: viewModel.offers,
                    benefits: viewModel.benefits, payment: .init(payments), isWorking: viewModel.isWorking),
                actions: .init(
                    subscribe: { plan in Task { await viewModel.subscribe(plan) } },
                    cancel: { Task { await viewModel.cancel() } },
                    resume: { Task { await viewModel.resume() } },
                    changePlan: { plan in Task { await viewModel.changePlan(to: plan) } },
                    payment: .init(
                        payments, retryPurchase: { Task { await viewModel.retryPurchase() } }),
                    reload: { Task { await viewModel.load() } },
                    openTransactions: openTransactions)
            )
            .refreshable { await viewModel.start() }
        }
    }
}
