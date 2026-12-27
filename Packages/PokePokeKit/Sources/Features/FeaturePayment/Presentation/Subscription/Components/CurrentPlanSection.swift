import DesignSystem
import Localization
import PaymentDomain
import SwiftUI

/// Gói hiện tại theo trạng thái (api.md §19.3) cùng nút hủy / nối lại / bỏ đổi gói.
struct CurrentPlanSection: View {
    let subscription: Subscription?
    let isWorking: Bool
    let cancel: () -> Void
    let resume: () -> Void
    let changePlan: (String) -> Void
    @State private var isConfirmingCancel = false

    var body: some View {
        Section(L10n.string("subscription_current")) {
            if let subscription {
                rows(subscription)
            } else {
                Label(L10n.string("subscription_none"), systemImage: "star.slash").font(.headline)
            }
        }
    }

    @ViewBuilder private func rows(_ subscription: Subscription) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: planNameText(subscription.planId) ?? L10n.string("subscription_plan_other"))
                .font(.title3.weight(.semibold))
            Label(statusTitle(subscription.status), systemImage: statusImage(subscription.status))
                .font(.subheadline)
                .foregroundStyle(subscription.status == .pastDue ? Color.red : Color.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("subscription_status")
        if let detail = detail(subscription) {
            Text(verbatim: detail)
        }
        if subscription.status != .expired, let next = subscription.nextPlanId, let name = planNameText(next) {
            Text(L10n.string("subscription_next_plan", name)).foregroundStyle(.secondary)
            Button(L10n.string("subscription_keep_plan")) { changePlan(subscription.planId) }
                .disabled(isWorking)
                .accessibilityIdentifier("subscription_keep_plan")
        }
        if let card = subscription.cardLast4 {
            Text(L10n.string("subscription_card", card)).font(.footnote).foregroundStyle(.secondary)
        }
        if subscription.testMode {
            Label(L10n.string("subscription_test_mode"), systemImage: "testtube.2")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("subscription_test_mode")
        }
        switch subscription.status {
        case .active, .pastDue:
            button(L10n.string("subscription_cancel"), role: .destructive, id: "subscription_cancel") {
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
            button(L10n.string("subscription_resume"), id: "subscription_resume", action: resume)
        case .expired, .unknown:
            EmptyView()
        }
    }

    private func button(
        _ title: String, role: ButtonRole? = nil, id: String, action: @escaping () -> Void
    ) -> some View {
        Button(role: role, action: action) {
            HStack {
                Text(verbatim: title)
                if isWorking {
                    Spacer()
                    ProgressView()
                }
            }
        }
        .disabled(isWorking)
        .accessibilityIdentifier(id)
    }

    private func statusTitle(_ status: Subscription.Status) -> String {
        L10n.string("subscription_status_\(status.rawValue)")
    }

    private func statusImage(_ status: Subscription.Status) -> String {
        switch status {
        case .active: "checkmark.seal.fill"
        case .canceled: "calendar.badge.minus"
        case .pastDue: "exclamationmark.triangle.fill"
        case .expired: "clock.badge.xmark"
        case .unknown: "questionmark.circle"
        }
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
        case .unknown: return nil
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
