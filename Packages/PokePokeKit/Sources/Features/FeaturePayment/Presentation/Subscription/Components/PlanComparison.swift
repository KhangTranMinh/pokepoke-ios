import DesignSystem
import Localization
import PaymentDomain
import SwiftUI

/// Các gói cạnh nhau, mỗi quyền lợi một hàng; chữ cỡ accessibility thì xếp chồng từng gói.
struct PlanComparison: View {
    let offers: [PlanOffer]
    /// Chỉ quyền lợi dùng được trên iOS.
    let benefits: [PlanBenefit]
    let subscription: Subscription?
    let buyingProductId: String?
    let isDisabled: (PlanOffer) -> Bool
    let choose: (PlanOffer) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.pokeTheme) private var theme

    private var isStacked: Bool { typeSize.isAccessibilitySize }
    /// Cột hẹp (iPhone): lời nhắc nâng cấp nằm dưới bảng, không nằm dưới nút.
    private var isNoteInColumn: Bool { !isStacked && sizeClass == .regular }

    var body: some View {
        Section {
            if isStacked {
                ForEach(offers) { stacked($0) }
            } else {
                table
            }
            if !isNoteInColumn, offers.contains(where: { $0.action == .upgrade }) { upgradeNote }
        } header: {
            Text(L10n.string("subscription_plans"))
        }
    }

    private var table: some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                ForEach(offers) { offer in
                    cell(offer, corners: .top) {
                        VStack(spacing: 2) {
                            Text(verbatim: columnName(offer.plan.id)).font(.headline)
                            Text(verbatim: planPriceText(offer.plan))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(theme.primary)
                        }
                        .multilineTextAlignment(.center)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(
                            Text(verbatim: "\(planNameText(offer.plan.id) ?? ""), \(planPriceText(offer.plan))"))
                    }
                }
            }
            ForEach(benefits) { benefit in
                GridRow {
                    Text(verbatim: benefitTitle(benefit.key))
                        .font(.footnote)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .overlay(alignment: .top) { Divider() }
                        .accessibilityHidden(true)  // mỗi ô giá trị đã đọc tên quyền lợi
                    ForEach(offers) { offer in
                        cell(offer) {
                            Text(verbatim: value(benefit, offer))
                                .font(.subheadline.monospacedDigit())
                                .accessibilityLabel(Text(verbatim: spoken(benefit, offer)))
                                .accessibilityIdentifier(
                                    "subscription_benefit_\(benefit.key.rawValue)_\(offer.plan.id)")
                        }
                        .overlay(alignment: .top) { Divider() }
                    }
                }
            }
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                ForEach(offers) { offer in
                    cell(offer, corners: .bottom) {
                        VStack(spacing: 4) {
                            button(offer)
                            if isNoteInColumn, offer.action == .upgrade { upgradeNote }
                        }
                        .frame(maxHeight: .infinity, alignment: .top)
                    }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Một ô của cột gói; cột gói đang dùng tô nhẹ.
    private func cell<Content: View>(
        _ offer: PlanOffer, corners: VerticalEdge? = nil, @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .padding(.horizontal, 4)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                offer.isCurrent(subscription) ? theme.primaryContainer.opacity(0.5) : .clear,
                in: UnevenRoundedRectangle(
                    topLeadingRadius: corners == .top ? 12 : 0, bottomLeadingRadius: corners == .bottom ? 12 : 0,
                    bottomTrailingRadius: corners == .bottom ? 12 : 0, topTrailingRadius: corners == .top ? 12 : 0))
    }

    private func stacked(_ offer: PlanOffer) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: planNameText(offer.plan.id) ?? "").font(.headline)
                Text(verbatim: planPriceText(offer.plan)).monospacedDigit().foregroundStyle(theme.primary)
            }
            .accessibilityElement(children: .combine)
            ForEach(benefits) { benefit in
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: benefitTitle(benefit.key)).font(.footnote).foregroundStyle(.secondary)
                    Text(verbatim: value(benefit, offer)).monospacedDigit()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: spoken(benefit, offer)))
            }
            button(offer)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .listRowBackground(
            offer.isCurrent(subscription)
                ? theme.primaryContainer.opacity(0.5) : Color(.secondarySystemGroupedBackground))
    }

    private func button(_ offer: PlanOffer) -> some View {
        PlanButton(
            offer: offer, subscription: subscription, isBuying: buyingProductId == offer.plan.id,
            isDisabled: isDisabled(offer)
        ) {
            choose(offer)
        }
    }

    private var upgradeNote: some View {
        Text(L10n.string("subscription_upgrade_note"))
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(isNoteInColumn ? .center : .leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func columnName(_ planId: String) -> String {
        L10n.string(planId == SubscriptionPlan.yearly ? "subscription_column_yearly" : "subscription_column_monthly")
    }

    private func value(_ benefit: PlanBenefit, _ offer: PlanOffer) -> String {
        benefitValueText(offer.plan.id == SubscriptionPlan.yearly ? benefit.yearly : benefit.monthly, key: benefit.key)
    }

    /// VoiceOver: quyền lợi, gói, giá trị.
    private func spoken(_ benefit: PlanBenefit, _ offer: PlanOffer) -> String {
        "\(benefitTitle(benefit.key)), \(planNameText(offer.plan.id) ?? ""), \(value(benefit, offer))"
    }
}
