import DesignSystem
import Localization
import SwiftUI

struct CreditRow: View {
    let credit: CreditSummary
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack {
            // Chữ cỡ accessibility: số dư xuống dòng dưới, không bẻ chữ "Credit".
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    title
                    balance
                }
                Spacer()
            } else {
                title
                Spacer()
                balance
            }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label {
                Text(L10n.string("profile_credit"))
            } icon: {
                PokeIconView(.credit)
            }
            if credit.hasPending {
                Text(L10n.string("profile_payment_pending")).font(.footnote).foregroundStyle(.secondary)
            }
            if credit.isStale {
                Text(L10n.string("profile_credit_stale")).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var balance: some View {
        if let value = credit.balance {
            Text(verbatim: value.formatted(.number.locale(Locale(identifier: L10n.language))))
                .foregroundStyle(.secondary).monospacedDigit()
        }
    }
}
