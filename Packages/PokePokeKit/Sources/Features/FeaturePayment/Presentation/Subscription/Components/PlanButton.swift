import Localization
import PaymentDomain
import SwiftUI

/// Cuối mỗi gói: nút mua / đổi, hoặc chữ "Đang dùng".
struct PlanButton: View {
    let offer: PlanOffer
    let subscription: Subscription?
    let isBuying: Bool
    let isDisabled: Bool
    let action: () -> Void

    var body: some View {
        if let title {
            if offer.action == .changeAtPeriodEnd {
                button(title).buttonStyle(.bordered)
            } else {
                button(title).buttonStyle(.borderedProminent)
            }
        } else if let note = offer.note(subscription) {
            Text(verbatim: noteText(note))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44)
                .accessibilityLabel(Text(verbatim: spoken(noteText(note))))
        }
    }

    private func button(_ title: String) -> some View {
        Button(action: action) {
            Group {
                if isBuying {
                    ProgressView()
                } else {
                    Text(verbatim: title).font(.footnote.weight(.semibold)).multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 30)
        }
        .disabled(isDisabled)
        .accessibilityLabel(Text(verbatim: spoken(title)))
        .accessibilityIdentifier("subscription_plan_\(offer.plan.id)")
    }

    /// VoiceOver đọc kèm tên gói.
    private func spoken(_ text: String) -> String { "\(text), \(planNameText(offer.plan.id) ?? "")" }

    private func noteText(_ note: PlanOffer.Note) -> String {
        L10n.string(note == .current ? "subscription_status_active" : "subscription_from_next_period")
    }

    private var title: String? {
        switch offer.action {
        case .subscribe: L10n.string("subscription_action_subscribe")
        case .upgrade: L10n.string("subscription_action_upgrade")
        case .payOwed: L10n.string("subscription_action_pay")
        case .changeAtPeriodEnd: L10n.string("subscription_action_change")
        case .none: nil
        }
    }
}
