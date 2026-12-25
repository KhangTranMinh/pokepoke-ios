import Core
import Domain
import Foundation
import Localization
import SwiftUI

private var appLocale: Locale { Locale(identifier: L10n.language) }

/// "25.000 ₫" / "₫25,000"; hoàn tiền là số âm.
func priceText(_ vnd: Int) -> String { vnd.formatted(.currency(code: "VND").locale(appLocale)) }

func countText(_ value: Int) -> String { value.formatted(.number.locale(appLocale)) }

/// "+300" / "-300".
func signedText(_ value: Int) -> String { value.formatted(.number.sign(strategy: .always()).locale(appLocale)) }

func dateTimeText(_ date: Date) -> String {
    date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(appLocale))
}

func paymentFailureText(_ failure: PaymentFailure) -> String { L10n.string("store_failure_\(failure.rawValue)") }

func transactionKindText(_ kind: TransactionKind) -> String { L10n.string("transactions_kind_\(kind.rawValue)") }

/// Tên sản phẩm của một dòng lịch sử; không biết thì nil.
func transactionProductText(_ item: StoreTransaction) -> String? {
    if let credits = item.credits { return L10n.string("store_pack", countText(abs(credits))) }
    switch item.productId {
    case "monthly": return L10n.string("store_plan_monthly")
    case "yearly": return L10n.string("store_plan_yearly")
    default: return nil
    }
}

/// Mọi màn thanh toán đều nói đây là mô phỏng.
struct SimulatedNotice: View {
    var body: some View {
        Label(L10n.string("store_simulated"), systemImage: "info.circle")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .accessibilityIdentifier("store_simulated")
    }
}
