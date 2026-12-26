import CreditDomain
import Foundation
import Localization

func creditReasonText(_ reason: CreditReason) -> String { L10n.string("credit_reason_\(reason.rawValue)") }

/// "+50" / "-1".
func creditAmountText(_ amount: Int) -> String {
    amount.formatted(.number.sign(strategy: .always()).locale(Locale(identifier: L10n.language)))
}
