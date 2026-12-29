import DesignSystem
import Localization
import SwiftUI

public struct SubscriptionView: View {
    @State private var viewModel: SubscriptionViewModel
    @Environment(\.scenePhase) private var scenePhase

    public init(viewModel: SubscriptionViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    public var body: some View {
        content
            .navigationTitle(L10n.string("subscription_title"))
            .modifier(SimulatedSubtitle())
            .task { await viewModel.start() }
            .task(id: viewModel.subscription) { await viewModel.followDeadline() }
            .onChange(of: viewModel.payments.finishedPlanPayments) { _, _ in Task { await viewModel.paymentFinished() } }
            .onChange(of: viewModel.payments.purchaseFailure) { _, _ in Task { await viewModel.purchaseFailed() } }
            .onChange(of: scenePhase) { old, phase in
                if phase == .active, old == .background { Task { await viewModel.load() } }
            }
            .errorAlert($viewModel.error)
    }

    @ViewBuilder private var content: some View {
        let payments = viewModel.payments
        let hasPayment = payments.processing?.isPlan == true
        switch viewModel.phase {
        case .loading where !hasPayment:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let error) where !hasPayment:
            ErrorView(error: error) { Task { await viewModel.load() } }
        default:
            SubscriptionContent(
                state: .init(
                    phase: viewModel.phase, subscription: viewModel.subscription, offers: viewModel.offers,
                    benefits: viewModel.benefits, purchase: .init(payments, forPlan: true), isWorking: viewModel.isWorking),
                actions: .init(
                    subscribe: { plan in Task { await viewModel.subscribe(plan) } },
                    cancel: { Task { await viewModel.cancel() } },
                    resume: { Task { await viewModel.resume() } },
                    changePlan: { plan in Task { await viewModel.changePlan(to: plan) } },
                    followProcessing: { await payments.followProcessing() },
                    reload: { Task { await viewModel.load() } })
            )
            .refreshable { await viewModel.start() }
        }
    }
}
