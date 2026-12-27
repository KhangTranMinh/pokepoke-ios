import DesignSystem
import Localization
import SwiftUI

struct CreditRow: View {
    let credit: CreditSummary
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack {
            // Chữ cỡ accessibility: số dư xuống dòng dưới tên, không bẻ chữ "Credit".
            RowLabel(
                title: L10n.string("me_credit"), value: typeSize.isAccessibilitySize ? balance : nil,
                details: details
            ) { PokeIconView(.credit) }
            Spacer()
            if !typeSize.isAccessibilitySize, let balance {
                Text(verbatim: balance).foregroundStyle(.secondary).monospacedDigit()
            }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }

    private var balance: String? {
        credit.balance?.formatted(.number.locale(Locale(identifier: L10n.language)))
    }

    private var details: [String] {
        (credit.hasPending ? [L10n.string("me_payment_pending")] : [])
            + (credit.isStale ? [L10n.string("me_credit_stale")] : [])
    }
}
