import DesignSystem
import Localization
import PaymentDomain
import SwiftUI

/// Không biết ViewModel → preview được.
struct SubscriptionContent: View {
    struct State {
        var phase: SubscriptionViewModel.Phase = .loaded
        var subscription: Subscription?
        var offers: [PlanOffer] = []
        var benefits: [PlanBenefit] = []
        var purchase = PurchaseState()
        var isWorking = false
    }

    struct Actions {
        var subscribe: (String) -> Void = { _ in }
        var cancel: () -> Void = {}
        var resume: () -> Void = {}
        var changePlan: (String) -> Void = { _ in }
        /// Chạy chừng nào dòng "đang xử lý" còn hiện.
        var followProcessing: @MainActor () async -> Void = {}
        var reload: () -> Void = {}
    }

    let state: State
    let actions: Actions

    var body: some View {
        List {
            if state.purchase.isProcessing { ProcessingSection(follow: actions.followProcessing) }
            switch state.phase {
            case .loading:
                Section { ProgressView().frame(maxWidth: .infinity) }
            case .failed(let error):
                Section {
                    Text(verbatim: error.message).foregroundStyle(.secondary)
                    Button(L10n.string("ui_retry"), action: actions.reload)
                }
            case .loaded:
                loaded
            }
        }
        .listStyle(.insetGrouped)
        .frame(maxWidth: 700)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var loaded: some View {
        CurrentPlanSection(
            subscription: state.subscription, isWorking: state.isWorking, cancel: actions.cancel,
            resume: actions.resume, changePlan: actions.changePlan)
        if state.offers.isEmpty {
            Section(L10n.string("subscription_plans")) {
                Text(L10n.string("subscription_empty")).foregroundStyle(.secondary)
            }
        } else {
            PlanComparison(
                offers: state.offers, benefits: state.benefits.filter(\.isAvailableOnIOS),
                subscription: state.subscription, buyingProductId: state.purchase.buyingProductId,
                isDisabled: {
                    state.isWorking || ($0.action != .changeAtPeriodEnd && !state.purchase.canPurchase)
                },
                choose: { offer in
                    if offer.action == .changeAtPeriodEnd {
                        actions.changePlan(offer.plan.id)
                    } else {
                        actions.subscribe(offer.plan.id)
                    }
                })
        }
    }
}
