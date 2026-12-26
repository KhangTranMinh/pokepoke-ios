import CreditDomain
import Localization
import SwiftUI

struct CreditEntryRow: View {
    let entry: CreditEntry

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: creditReasonText(entry.reason)).font(.headline)
                Text(
                    verbatim: entry.createdAt.formatted(
                        Date.FormatStyle(date: .abbreviated, time: .shortened)
                            .locale(Locale(identifier: L10n.language)))
                )
                .font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(verbatim: creditAmountText(entry.amount))
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(entry.amount > 0 ? Color.green : Color.primary)
                Text(L10n.string("credit_balance_after", entry.balanceAfter))
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("credit_entry_\(entry.id)")
    }
}
