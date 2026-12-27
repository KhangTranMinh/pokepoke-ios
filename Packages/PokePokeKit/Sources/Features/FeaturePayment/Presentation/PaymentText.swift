import Foundation
import Localization
import PaymentDomain

private var appLocale: Locale { Locale(identifier: L10n.language) }

/// "25.000 ₫" / "₫25,000"; hoàn tiền là số âm.
func priceText(_ vnd: Int) -> String { vnd.formatted(.currency(code: "VND").locale(appLocale)) }

func countText(_ value: Int) -> String { value.formatted(.number.locale(appLocale)) }

/// "+300" / "-300".
func signedText(_ value: Int) -> String { value.formatted(.number.sign(strategy: .always()).locale(appLocale)) }

func dateTimeText(_ date: Date) -> String {
    date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(appLocale))
}

func paymentFailureText(_ failure: PaymentFailure) -> String { L10n.string("payment_failure_\(failure.rawValue)") }

func transactionKindText(_ kind: TransactionKind) -> String { L10n.string("transactions_kind_\(kind.rawValue)") }

/// Tên sản phẩm của một dòng lịch sử; không biết thì nil.
func transactionProductText(_ item: PaymentTransaction) -> String? {
    if let credits = item.credits { return L10n.string("payment_pack", countText(abs(credits))) }
    return planNameText(item.productId)
}

/// Tên gói subscription; không phải gói app biết thì nil.
func planNameText(_ planId: String) -> String? {
    switch planId {
    case SubscriptionPlan.monthly: L10n.string("payment_plan_monthly")
    case SubscriptionPlan.yearly: L10n.string("payment_plan_yearly")
    default: nil
    }
}

func planPriceText(_ plan: SubscriptionPlan) -> String {
    let key = plan.id == SubscriptionPlan.yearly ? "subscription_price_year" : "subscription_price_month"
    return L10n.string(key, priceText(plan.priceVnd))
}

/// Kỳ test dài vài phút → giờ đủ giây (api.md §19.3).
func subscriptionDateText(_ date: Date, testMode: Bool) -> String {
    date.formatted(
        Date.FormatStyle(date: .abbreviated, time: testMode ? .standard : .shortened).locale(appLocale))
}

func benefitTitle(_ key: PlanBenefit.Key) -> String { L10n.string("subscription_benefit_\(key.rawValue)") }

func benefitValueText(_ value: Int, key: PlanBenefit.Key) -> String {
    switch value {
    case PlanBenefit.all: L10n.string("subscription_value_all")
    case 0: L10n.string("subscription_value_none")
    default: key == .rewardDiscountPercent ? L10n.string("subscription_value_percent", countText(value)) : countText(value)
    }
}
