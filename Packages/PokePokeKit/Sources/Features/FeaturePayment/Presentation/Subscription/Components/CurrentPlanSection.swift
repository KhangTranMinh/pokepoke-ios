import Localization
import PaymentDomain
import SwiftUI

/// Gói hiện tại, gọn (docs backend): tên · thẻ + nút nhỏ, dưới là ngày theo trạng thái.
struct CurrentPlanSection: View {
    let subscription: Subscription?
    let isWorking: Bool
    let cancel: () -> Void
    let resume: () -> Void
    let changePlan: (String) -> Void
    @State private var isConfirmingCancel = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Section(L10n.string("subscription_current")) {
            if let subscription {
                rows(subscription)
            } else {
                Text(L10n.string("subscription_none")).accessibilityIdentifier("subscription_status")
            }
        }
    }

    @ViewBuilder private func rows(_ subscription: Subscription) -> some View {
        // Chữ cỡ accessibility: nút xuống dưới.
        let layout =
            typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title(subscription)).font(.headline)
                if let detail = detail(subscription) {
                    Text(verbatim: detail)
                        .font(.subheadline)
                        .foregroundStyle(subscription.status == .pastDue ? Color.red : Color.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("subscription_status")
            action(subscription)
        }
        if subscription.status != .expired, let next = subscription.nextPlanId, let name = planNameText(next) {
            VStack(alignment: .leading, spacing: 0) {
                Text(L10n.string("subscription_next_plan", name)).foregroundStyle(.secondary)
                textButton(L10n.string("subscription_keep_plan"), id: "subscription_keep_plan") {
                    changePlan(subscription.planId)
                }
            }
            .font(.subheadline)
        }
        if subscription.testMode {
            Label(L10n.string("subscription_test_mode"), systemImage: "testtube.2")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("subscription_test_mode")
        }
    }

    @ViewBuilder private func action(_ subscription: Subscription) -> some View {
        switch subscription.status {
        case .active, .pastDue:
            textButton(
                L10n.string("subscription_cancel_short"), label: L10n.string("subscription_cancel"), role: .destructive,
                id: "subscription_cancel"
            ) {
                isConfirmingCancel = true
            }
            // Gắn vào chính nút: từ iOS 26 dialog trỏ vào view nguồn.
            .confirmationDialog(
                L10n.string("subscription_cancel_title"), isPresented: $isConfirmingCancel,
                titleVisibility: .visible
            ) {
                Button(L10n.string("subscription_cancel"), role: .destructive, action: cancel)
                Button(L10n.string("designsystem_cancel"), role: .cancel) {}
            } message: {
                Text(verbatim: cancelMessage(subscription))
            }
        case .canceled:
            textButton(
                L10n.string("subscription_resume_short"), label: L10n.string("subscription_resume"),
                id: "subscription_resume", action: resume)
        case .expired, .unknown:
            EmptyView()
        }
    }

    /// Nút chữ nhỏ, vùng chạm 44 pt. `.borderless`: chỉ nút ăn chạm, không phải cả hàng.
    private func textButton(
        _ title: String, label: String? = nil, role: ButtonRole? = nil, id: String, action: @escaping () -> Void
    ) -> some View {
        Button(role: role, action: action) {
            HStack(spacing: 6) {
                if isWorking { ProgressView() }
                Text(verbatim: title).font(.subheadline)
            }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(isWorking)
        .accessibilityLabel(Text(verbatim: label ?? title))
        .accessibilityIdentifier(id)
    }

    private func title(_ subscription: Subscription) -> String {
        let name = planNameText(subscription.planId) ?? L10n.string("subscription_plan_other")
        return subscription.cardLast4.map { "\(name) · •••• \($0)" } ?? name
    }

    private func detail(_ subscription: Subscription) -> String? {
        let testMode = subscription.testMode
        let end = subscriptionDateText(subscription.currentPeriodEnd, testMode: testMode)
        switch subscription.status {
        case .active: return L10n.string("subscription_renews_at", end)
        case .canceled: return L10n.string("subscription_ends_at", end)
        case .pastDue:
            let grace = subscription.graceEndsAt ?? subscription.currentPeriodEnd
            return L10n.string("subscription_grace_until", subscriptionDateText(grace, testMode: testMode))
        case .expired: return L10n.string("subscription_expired_at", end)
        case .unknown: return L10n.string("subscription_status_unknown")
        }
    }

    private func cancelMessage(_ subscription: Subscription) -> String {
        subscription.status == .pastDue
            ? L10n.string("subscription_cancel_message_past_due")
            : L10n.string(
                "subscription_cancel_message",
                subscriptionDateText(subscription.currentPeriodEnd, testMode: subscription.testMode))
    }
}
