import DesignSystem
import Localization
import ShopDomain
import SwiftUI

/// Không biết ViewModel → preview được.
struct SubscriptionContent: View {
    struct State {
        var phase: SubscriptionViewModel.Phase = .loaded
        var subscription: Subscription?
        var offers: [PlanOffer] = []
        var benefits: [PlanBenefit] = []
        var payment = PaymentSectionsState()
        var isWorking = false
    }

    struct Actions {
        var subscribe: (String) -> Void = { _ in }
        var cancel: () -> Void = {}
        var resume: () -> Void = {}
        var changePlan: (String) -> Void = { _ in }
        var payment = PaymentSectionsActions()
        var reload: () -> Void = {}
        var openTransactions: () -> Void = {}
    }

    let state: State
    let actions: Actions

    var body: some View {
        List {
            Section { SimulatedNotice() }
            PaymentSections(state: state.payment, actions: actions.payment)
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
            Section {
                Button(action: actions.openTransactions) {
                    ShopLinkRow(title: L10n.string("transactions_title"), systemImage: "list.bullet.rectangle")
                }
                .foregroundStyle(.primary)
                .accessibilityIdentifier("subscription_transactions")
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
        Section(L10n.string("subscription_plans")) {
            if state.offers.isEmpty {
                Text(L10n.string("subscription_empty")).foregroundStyle(.secondary)
            }
            ForEach(state.offers) { offer in
                PlanOfferRow(
                    offer: offer, isBuying: state.payment.buyingProductId == offer.plan.id,
                    isDisabled: state.isWorking || (offer.action != .changeAtPeriodEnd && !state.payment.canPurchase)
                ) {
                    if offer.action == .changeAtPeriodEnd {
                        actions.changePlan(offer.plan.id)
                    } else {
                        actions.subscribe(offer.plan.id)
                    }
                }
            }
        }
        if !state.benefits.isEmpty {
            Section(L10n.string("subscription_benefits")) {
                ForEach(state.benefits) { BenefitRow(benefit: $0) }
            }
        }
    }
}
