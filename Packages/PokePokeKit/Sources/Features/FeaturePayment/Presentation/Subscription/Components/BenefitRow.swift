import Localization
import PaymentDomain
import SwiftUI

/// Một quyền lợi với ba mức: miễn phí, gói tháng, gói năm. Không dùng được trên iOS thì làm mờ.
struct BenefitRow: View {
    let benefit: PlanBenefit
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: benefitTitle(benefit.key)).font(.subheadline.weight(.semibold))
            if benefit.isAvailableOnIOS {
                // Chữ cỡ accessibility: xếp dọc.
                let layout =
                    typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                    : AnyLayout(HStackLayout(spacing: 8))
                layout {
                    tier(L10n.string("subscription_tier_free"), benefit.free)
                    tier(L10n.string("payment_plan_monthly"), benefit.monthly)
                    tier(L10n.string("payment_plan_yearly"), benefit.yearly)
                }
            } else {
                Text(L10n.string("subscription_not_available")).font(.footnote)
            }
        }
        .foregroundStyle(benefit.isAvailableOnIOS ? Color.primary : Color.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("subscription_benefit_\(benefit.key.rawValue)")
    }

    private func tier(_ title: String, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: title).font(.caption).foregroundStyle(.secondary)
            Text(verbatim: benefitValueText(value, key: benefit.key)).font(.body.monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
