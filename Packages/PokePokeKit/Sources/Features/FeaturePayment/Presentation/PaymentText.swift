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

/// Dòng đầu của lịch sử: sản phẩm, thêm "gia hạn" / "hoàn tiền". Sản phẩm lạ → tên loại giao dịch.
func transactionTitle(_ item: PaymentTransaction) -> String {
    let product = item.credits.map { L10n.string("payment_pack", countText(abs($0))) } ?? planNameText(item.productId)
    guard let product else { return transactionKindText(item.kind) }
    return switch item.kind {
    case .subscriptionRenewal: L10n.string("transactions_product_renewal", product)
    case .refund: L10n.string("transactions_product_refund", product)
    case .topup, .subscriptionPurchase, .other: product
    }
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

/// Chỉ ngày; kỳ test dài vài phút → thêm giờ đủ giây (api.md §19.3).
func subscriptionDateText(_ date: Date, testMode: Bool) -> String {
    date.formatted(
        Date.FormatStyle(date: .abbreviated, time: testMode ? .standard : .omitted).locale(appLocale))
}

func benefitTitle(_ key: PlanBenefit.Key) -> String { L10n.string("subscription_benefit_\(key.rawValue)") }

func benefitValueText(_ value: Int, key: PlanBenefit.Key) -> String {
    switch value {
    case PlanBenefit.all: L10n.string("subscription_value_all")
    case 0: L10n.string("subscription_value_none")
    default: key == .rewardDiscountPercent ? L10n.string("subscription_value_percent", countText(value)) : countText(value)
    }
}

/// Nội dung alert thành công; nil = chỉ có tiêu đề. Gói: tên gói; credit: số vừa cộng và số dư, thiếu gì bỏ câu đó.
func paymentSuccessMessage(_ success: PaymentSuccess, language: String = L10n.language) -> String? {
    let payment = success.payment
    let count = { (value: Int) in value.formatted(.number.locale(Locale(identifier: language))) }
    if payment.isPlan {
        let column =
            payment.productId == SubscriptionPlan.yearly
            ? "subscription_column_yearly" : "subscription_column_monthly"
        return L10n.string("payment_success_plan", language: language, [L10n.string(column, language: language)])
    }
    let sentences = [
        success.credits.map { L10n.string("payment_success_added", language: language, [count($0)]) },
        payment.creditBalance.map { L10n.string("payment_new_balance", language: language, [count($0)]) },
    ].compactMap { $0 }
    return sentences.isEmpty ? nil : sentences.joined(separator: " ")
}
