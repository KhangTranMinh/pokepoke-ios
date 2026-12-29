import DesignSystem
import Localization
import PaymentDomain
import SwiftUI

/// Không biết ViewModel → preview được.
struct TopUpContent: View {
    struct State {
        var packs: [CreditPack] = []
        var phase: TopUpViewModel.Phase = .loaded
        var purchase = PurchaseState()
        var showsPacks = true
    }

    struct Actions {
        var purchase: (CreditPack) -> Void = { _ in }
        /// Chạy chừng nào dòng "đang xử lý" còn hiện.
        var followProcessing: @MainActor () async -> Void = {}
        var reload: () -> Void = {}
    }

    let state: State
    let actions: Actions
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.pokeTheme) private var theme

    var body: some View {
        if state.purchase.isProcessing { ProcessingSection(follow: actions.followProcessing) }
        if state.showsPacks {
            Section(L10n.string("credit_topup_section")) { packRows }
        }
    }

    @ViewBuilder private var packRows: some View {
        if state.phase == .loading {
            ProgressView().frame(maxWidth: .infinity)
        } else if case .failed(let error) = state.phase {
            Text(verbatim: error.message).foregroundStyle(.secondary)
            Button(L10n.string("ui_retry"), action: actions.reload)
                .accessibilityIdentifier("payment_packs_retry")
        } else if state.packs.isEmpty {
            Text(L10n.string("payment_empty")).foregroundStyle(.secondary)
        } else {
            ForEach(state.packs) { pack in
                Button {
                    actions.purchase(pack)
                } label: {
                    packLabel(pack).contentShape(Rectangle())
                }
                .foregroundStyle(.primary)
                .disabled(!state.purchase.canPurchase)
                .accessibilityIdentifier("payment_pack_\(pack.id)")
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
                Text(L10n.string("payment_credits", countText(pack.credits)))
            } icon: {
                PokeIconView(.credit)
            }
            .font(.headline)
            if !typeSize.isAccessibilitySize { Spacer() }
            if state.purchase.buyingProductId == pack.id {
                ProgressView()
            } else {
                Text(verbatim: priceText(pack.priceVnd)).monospacedDigit().foregroundStyle(theme.primary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
