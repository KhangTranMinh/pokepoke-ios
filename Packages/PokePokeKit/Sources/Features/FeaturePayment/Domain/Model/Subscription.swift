import Foundation

/// Gói hiện tại của user (`GET v1/payments/subscription`, docs backend).
public struct Subscription: Equatable, Sendable {
    /// Giá trị lạ → `.unknown`: chỉ hiện, không có thao tác.
    public enum Status: String, Sendable {
        case active, canceled, expired
        case pastDue = "past_due"
        case unknown
    }

    public let planId: String
    public let status: Status
    public let currentPeriodStart: Date
    public let currentPeriodEnd: Date
    /// Chỉ khi `pastDue`.
    public let graceEndsAt: Date?
    /// Chỉ khi có đổi gói đang chờ.
    public let nextPlanId: String?
    public let cardLast4: String?
    /// Kỳ đang chạy là kỳ test: 1 tháng = 3 phút, 1 năm = 10 phút.
    public let testMode: Bool

    /// Mốc server sẽ đổi trạng thái; nil = đã hết / không biết.
    public var nextDeadline: Date? {
        switch status {
        case .active, .canceled: currentPeriodEnd
        case .pastDue: graceEndsAt ?? currentPeriodEnd
        case .expired, .unknown: nil
        }
    }

    public init(
        planId: String, status: Status, currentPeriodStart: Date, currentPeriodEnd: Date, graceEndsAt: Date? = nil,
        nextPlanId: String? = nil, cardLast4: String? = nil, testMode: Bool = false
    ) {
        self.planId = planId; self.status = status; self.currentPeriodStart = currentPeriodStart
        self.currentPeriodEnd = currentPeriodEnd; self.graceEndsAt = graceEndsAt; self.nextPlanId = nextPlanId
        self.cardLast4 = cardLast4; self.testMode = testMode
    }
}
