import DesignSystem
import Localization
import PaymentDomain
import SwiftUI

struct PlanOfferRow: View {
    let offer: PlanOffer
    let isBuying: Bool
    let isDisabled: Bool
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.pokeTheme) private var theme

    var body: some View {
        if offer.action == .none {
            label.accessibilityElement(children: .combine)
        } else {
            Button(action: action) { label.contentShape(Rectangle()) }
                .foregroundStyle(.primary)
                .disabled(isDisabled)
                .accessibilityIdentifier("subscription_plan_\(offer.plan.id)")
        }
    }

    private var label: some View {
        // Chữ cỡ accessibility: xếp dọc.
        let layout =
            typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: planNameText(offer.plan.id) ?? "").font(.headline)
                if let hint { Text(verbatim: hint).font(.footnote).foregroundStyle(.secondary) }
            }
            if !typeSize.isAccessibilitySize { Spacer() }
            if isBuying {
                ProgressView()
            } else {
                Text(verbatim: planPriceText(offer.plan)).monospacedDigit().foregroundStyle(theme.primary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var hint: String? {
        switch offer.action {
        case .subscribe: L10n.string("subscription_action_subscribe")
        case .upgrade: L10n.string("subscription_action_upgrade")
        case .payOwed: L10n.string("subscription_action_pay")
        case .changeAtPeriodEnd: L10n.string("subscription_action_change")
        case .none: nil
        }
    }
}
