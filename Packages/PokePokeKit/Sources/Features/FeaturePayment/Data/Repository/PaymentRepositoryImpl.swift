import Foundation
import Networking
import PaymentDomain
import Storage
import Types

/// Cửa hàng, thanh toán, lịch sử giao dịch (docs backend). Chỉ lưu thanh toán đang chờ, ở UserDefaults dạng JSON.
public struct PaymentRepositoryImpl: PaymentRepository {
    static let pageSize = 20
    static let pendingKey = "payment.pending"

    private let client: HTTPClient
    private let store: any KeyValueStore

    public init(client: HTTPClient, store: any KeyValueStore) {
        self.client = client
        self.store = store
    }

    public func catalog() async throws(AppError) -> PaymentCatalog {
        let dto = try await client.send(HTTPRequest(.get, "v1/payments/products"), as: PaymentCatalogDTO.self)
        let knownPlans = [SubscriptionPlan.monthly, SubscriptionPlan.yearly]
        return PaymentCatalog(
            creditPacks: dto.creditPacks.map { CreditPack(id: $0.id, credits: $0.credits, priceVnd: $0.priceVnd) },
            // Gói / quyền lợi lạ: app không biết gọi tên → bỏ.
            plans: (dto.plans ?? []).filter { knownPlans.contains($0.id) }
                .map { SubscriptionPlan(id: $0.id, priceVnd: $0.priceVnd) },
            benefits: (dto.benefits ?? []).compactMap { benefit in
                guard let key = PlanBenefit.Key(rawValue: benefit.key), let values = benefit.values else { return nil }
                return PlanBenefit(
                    key: key, platforms: benefit.platforms ?? [], free: values.free, monthly: values.monthly,
                    yearly: values.yearly)
            })
    }

    public func subscription() async throws(AppError) -> Subscription? {
        try await subscription(HTTPRequest(.get, "v1/payments/subscription"))
    }

    public func cancelSubscription() async throws(AppError) -> Subscription? {
        try await subscription(HTTPRequest(.post, "v1/payments/subscription/cancel"))
    }

    public func resumeSubscription() async throws(AppError) -> Subscription? {
        try await subscription(HTTPRequest(.post, "v1/payments/subscription/resume"))
    }

    public func changePlan(to planId: String) async throws(AppError) -> Subscription? {
        let body = try await appErrorOf { try JSONCoding.encoder.encode(["planId": planId]) }
        return try await subscription(HTTPRequest(.post, "v1/payments/subscription/plan-change", body: body))
    }

    /// Bốn endpoint của gói trả cùng một dạng.
    private func subscription(_ request: HTTPRequest) async throws(AppError) -> Subscription? {
        try await client.send(request, as: SubscriptionResponseDTO.self).subscription?.model
    }

    public func createPayment(requestId: String, productId: String) async throws(AppError) -> PaymentCheckout {
        let body = try await appErrorOf {
            try JSONCoding.encoder.encode(["requestId": requestId, "productId": productId])
        }
        let dto = try await client.send(HTTPRequest(.post, "v1/payments/orders", body: body), as: PaymentCheckoutDTO.self)
        // SFSafariViewController chỉ mở được http(s), đưa scheme khác vào là crash.
        guard ["https", "http"].contains(dto.checkoutUrl.scheme?.lowercased()) else { throw .invalidData }
        return PaymentCheckout(payment: dto.payment.model, url: dto.checkoutUrl)
    }

    public func payment(id: String) async throws(AppError) -> Payment {
        try await client.send(HTTPRequest(.get, "v1/payments/orders/\(id)"), as: PaymentResponseDTO.self).payment.model
    }

    public func transactions(type: TransactionFilter, cursor: String?) async throws(AppError) -> TransactionPage {
        var query = [
            URLQueryItem(name: "type", value: type.rawValue),
            URLQueryItem(name: "limit", value: String(Self.pageSize)),
        ]
        if let cursor { query.append(URLQueryItem(name: "cursor", value: cursor)) }
        let page = try await client.send(HTTPRequest(.get, "v1/payments/transactions", query: query), as: TransactionPageDTO.self)
        return TransactionPage(
            items: page.items.map {
                PaymentTransaction(
                    id: $0.id, kind: TransactionKind(rawValue: $0.kind) ?? .other, productId: $0.productId,
                    amountVnd: $0.amountVnd, status: TransactionStatus(rawValue: $0.status) ?? .unknown,
                    failure: PaymentFailure(code: $0.failureCode), cardLast4: $0.cardLast4, credits: $0.credits,
                    periodStart: $0.periodStart, periodEnd: $0.periodEnd, createdAt: $0.createdAt)
            },
            nextCursor: page.nextCursor)
    }

    public func savedPendingPayment() -> PendingPayment? {
        guard let text = store.string(Self.pendingKey) else { return nil }
        return try? JSONCoding.decoder.decode(PendingPayment.self, from: Data(text.utf8))
    }

    public func savePendingPayment(_ pending: PendingPayment) {
        let data = try? JSONCoding.encoder.encode(pending)
        store.set(data.flatMap { String(data: $0, encoding: .utf8) }, Self.pendingKey)
    }

    public func clearPendingPayment() { store.set(nil, Self.pendingKey) }
}
