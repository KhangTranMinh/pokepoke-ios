import PaymentDomain

/// Một gói trên màn gói và việc bấm vào làm được (bảng "Mua gói khi đang có gói", docs backend).
public struct PlanOffer: Equatable, Sendable, Identifiable {
    public enum Action: Equatable, Sendable {
        /// Chưa có gói: mua.
        case subscribe
        /// Tháng → năm: trả tiền, đổi ngay.
        case upgrade
        /// `past_due`: trả kỳ đang nợ bằng thẻ mới.
        case payOwed
        /// Năm → tháng (hoặc bỏ đổi): `plan-change`, không trả tiền bây giờ.
        case changeAtPeriodEnd
        case none
    }

    public let plan: SubscriptionPlan
    public let action: Action
    public var id: String { plan.id }

    /// Chữ đứng thay nút ở gói không bấm được: gói đang dùng, gói sẽ chuyển sang kỳ sau.
    public enum Note: Equatable, Sendable { case current, next }

    public func note(_ subscription: Subscription?) -> Note? {
        guard action == .none, let subscription, subscription.status != .unknown else { return nil }
        if plan.id == subscription.planId { return .current }
        return plan.id == subscription.nextPlanId ? .next : nil
    }

    /// Gói đang dùng (để tô nhẹ cột của nó).
    public func isCurrent(_ subscription: Subscription?) -> Bool {
        subscription.map { $0.status != .expired && $0.planId == plan.id } ?? false
    }

    public static func offers(plans: [SubscriptionPlan], subscription: Subscription?) -> [PlanOffer] {
        plans.map { PlanOffer(plan: $0, action: action(for: $0.id, subscription: subscription)) }
    }

    private static func action(for planId: String, subscription: Subscription?) -> Action {
        guard let subscription, subscription.status != .expired else { return .subscribe }
        guard subscription.status != .unknown else { return .none }
        // Gói của kỳ đang nợ là gói sắp đổi, nếu có.
        if subscription.status == .pastDue, planId == subscription.nextPlanId ?? subscription.planId { return .payOwed }
        if planId == subscription.planId {
            // `past_due` đang chờ đổi gói: quay lại gói cũ qua plan-change.
            return subscription.status == .pastDue && subscription.nextPlanId != nil ? .changeAtPeriodEnd : .none
        }
        if planId == subscription.nextPlanId { return .none }
        if subscription.planId == SubscriptionPlan.monthly, planId == SubscriptionPlan.yearly { return .upgrade }
        if subscription.planId == SubscriptionPlan.yearly, planId == SubscriptionPlan.monthly {
            return .changeAtPeriodEnd
        }
        return .none
    }
}
