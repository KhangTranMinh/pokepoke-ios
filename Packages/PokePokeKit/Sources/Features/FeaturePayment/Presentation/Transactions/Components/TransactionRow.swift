import Localization
import PaymentDomain
import SwiftUI

/// Hai dòng: sản phẩm + số tiền; ngày giờ · thẻ + credit đã đổi. Thất bại thêm dòng lý do.
struct TransactionRow: View {
    let item: PaymentTransaction
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Chữ cỡ accessibility: xếp dọc, không ô nào bị ép.
        let line =
            typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        VStack(alignment: .leading, spacing: 2) {
            line {
                Text(verbatim: transactionTitle(item)).font(.headline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: priceText(item.amountVnd))
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(item.status == .failed ? Color.secondary : Color.primary)
            }
            line {
                Text(verbatim: footnote).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let change = item.creditChange {
                    Text(L10n.string("payment_credits", signedText(change)))
                        .monospacedDigit()
                        .foregroundStyle(change > 0 ? Color.green : Color.secondary)
                }
            }
            .font(.footnote)
            if item.status == .failed {
                Text(verbatim: item.failure.map(paymentFailureText) ?? L10n.string("transactions_failed"))
                    .font(.footnote).foregroundStyle(.red)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("transaction_\(item.id)")
    }

    private var footnote: String {
        let date = dateTimeText(item.createdAt)
        return item.cardLast4.map { "\(date) · •••• \($0)" } ?? date
    }
}
