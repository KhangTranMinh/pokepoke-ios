import DesignSystem
import Localization
import ShopDomain
import SwiftUI

/// Không biết ViewModel → preview được.
struct ShopContent: View {
    struct State {
        var balance: Int?
        var packs: [CreditPack] = []
        var phase: ShopViewModel.Phase = .loaded
        var payment = PaymentSectionsState()
        var showsSubscription = false
    }

    struct Actions {
        var purchase: (CreditPack) -> Void = { _ in }
        var payment = PaymentSectionsActions()
        var openSubscription: () -> Void = {}
        var reload: () -> Void = {}
        var openTransactions: () -> Void = {}
    }

    let state: State
    let actions: Actions
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.pokeTheme) private var theme

    var body: some View {
        List {
            Section {
                if let balance = state.balance {
                    LabeledContent(L10n.string("shop_balance")) {
                        Text(verbatim: countText(balance)).monospacedDigit()
                    }
                    .accessibilityIdentifier("shop_balance")
                }
            }
            PaymentSections(state: state.payment, actions: actions.payment)
            Section(L10n.string("shop_packs")) { packRows }
            Section {
                if state.showsSubscription {
                    Button(action: actions.openSubscription) {
                        ShopLinkRow(title: L10n.string("subscription_title")) { PokeIconView(.subscription) }
                    }
                    .foregroundStyle(.primary)
                    .accessibilityIdentifier("shop_subscription")
                }
                Button(action: actions.openTransactions) {
                    ShopLinkRow(title: L10n.string("transactions_title")) { PokeIconView(.transactions) }
                }
                .foregroundStyle(.primary)
                .accessibilityIdentifier("shop_transactions")
            }
        }
        .listStyle(.insetGrouped)
        .frame(maxWidth: 700)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var packRows: some View {
        if state.phase == .loading {
            ProgressView().frame(maxWidth: .infinity)
        } else if case .failed(let error) = state.phase {
            Text(verbatim: error.message).foregroundStyle(.secondary)
            Button(L10n.string("ui_retry"), action: actions.reload)
        } else if state.packs.isEmpty {
            Text(L10n.string("shop_empty")).foregroundStyle(.secondary)
        } else {
            ForEach(state.packs) { pack in
                Button {
                    actions.purchase(pack)
                } label: {
                    packLabel(pack).contentShape(Rectangle())
                }
                .foregroundStyle(.primary)
                .disabled(!state.payment.canPurchase)
                .accessibilityIdentifier("shop_pack_\(pack.id)")
            }
        }
    }

    private func packLabel(_ pack: CreditPack) -> some View {
        // Chữ cỡ accessibility: xếp dọc.
        let layout =
            typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            Label {
                Text(L10n.string("shop_credits", countText(pack.credits)))
            } icon: {
                PokeIconView(.credit)
            }
            .font(.headline)
            if !typeSize.isAccessibilitySize { Spacer() }
            if state.payment.buyingProductId == pack.id {
                ProgressView()
            } else {
                Text(verbatim: priceText(pack.priceVnd)).monospacedDigit().foregroundStyle(theme.primary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
