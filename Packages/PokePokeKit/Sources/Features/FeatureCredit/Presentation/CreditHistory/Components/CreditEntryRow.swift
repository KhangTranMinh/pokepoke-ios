import CreditDomain
import Localization
import SwiftUI

/// Hai dòng: lý do + số credit; ngày giờ + số dư sau đó.
struct CreditEntryRow: View {
    let entry: CreditEntry
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Chữ cỡ accessibility: xếp dọc, không ô nào bị ép.
        let line =
            typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        VStack(alignment: .leading, spacing: 2) {
            line {
                Text(verbatim: creditReasonText(entry.reason)).font(.headline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: creditAmountText(entry.amount))
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(entry.amount > 0 ? Color.green : Color.primary)
            }
            line {
                Text(
                    verbatim: entry.createdAt.formatted(
                        Date.FormatStyle(date: .abbreviated, time: .shortened)
                            .locale(Locale(identifier: L10n.language)))
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(L10n.string("credit_balance_after", entry.balanceAfter))
            }
            .font(.footnote).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("credit_entry_\(entry.id)")
    }
}
