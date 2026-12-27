import Localization
import PaymentDomain
import SwiftUI

struct TransactionRow: View {
    let item: PaymentTransaction
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout =
            stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: transactionKindText(item.kind)).font(.headline)
                if let product = transactionProductText(item) { Text(verbatim: product) }
                if item.status == .failed {
                    Label(failedText, systemImage: "exclamationmark.circle")
                        .font(.footnote).foregroundStyle(.red)
                }
                if let start = item.periodStart, let end = item.periodEnd {
                    Text(verbatim: "\(dateTimeText(start)) – \(dateTimeText(end))")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Text(verbatim: footnote).font(.footnote).foregroundStyle(.secondary)
            }
            if !stacked { Spacer() }
            VStack(alignment: stacked ? .leading : .trailing, spacing: 2) {
                Text(verbatim: priceText(item.amountVnd))
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(item.status == .failed ? Color.secondary : Color.primary)
                if let change = item.creditChange {
                    Text(L10n.string("payment_credits", signedText(change)))
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(change > 0 ? Color.green : Color.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("transaction_\(item.id)")
    }

    private var failedText: String {
        let failed = L10n.string("transactions_failed")
        return item.failure.map { "\(failed): \(paymentFailureText($0))" } ?? failed
    }

    private var footnote: String {
        let date = dateTimeText(item.createdAt)
        return item.cardLast4.map { "\(date) · •••• \($0)" } ?? date
    }
}
