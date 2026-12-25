import Core
import Domain
import Foundation
import Networking

/// Cửa hàng, thanh toán, lịch sử giao dịch (api.md §19). Chỉ lưu thanh toán đang chờ, ở UserDefaults dạng JSON.
public struct StoreRepositoryImpl: StoreRepository {
    static let pageSize = 20
    static let pendingKey = "store.pending_payment"

    struct CatalogDTO: Decodable {
        struct Pack: Decodable {
            let id: String
            let credits: Int
            let priceVnd: Int
        }
        let creditPacks: [Pack]
    }

    struct PaymentDTO: Decodable {
        let id: String
        let productId: String
        let amountVnd: Int
        let status: String
        let lastFailureCode: String?
        let creditBalance: Int?

        var model: Payment {
            Payment(
                id: id, productId: productId, amountVnd: amountVnd, status: PaymentStatus(rawValue: status) ?? .unknown,
                lastFailure: PaymentFailure(code: lastFailureCode), creditBalance: creditBalance)
        }
    }

    struct CheckoutDTO: Decodable {
        let payment: PaymentDTO
        let checkoutUrl: URL
    }

    struct PaymentResponseDTO: Decodable {
        let payment: PaymentDTO
    }

    struct PageDTO: Decodable {
        struct Item: Decodable {
            let id: String
            let kind: String
            let productId: String
            let amountVnd: Int
            let status: String
            let failureCode: String?
            let cardLast4: String?
            let credits: Int?
            let periodStart: Date?
            let periodEnd: Date?
            let createdAt: Date
        }
        let items: [Item]
        let nextCursor: String?
    }

    private let client: HTTPClient
    private let store: any KeyValueStore

    public init(client: HTTPClient, store: any KeyValueStore) {
        self.client = client
        self.store = store
    }

    public func catalog() async throws(AppError) -> StoreCatalog {
        let dto = try await client.send(HTTPRequest(.get, "v1/store"), as: CatalogDTO.self)
        return StoreCatalog(
            creditPacks: dto.creditPacks.map { CreditPack(id: $0.id, credits: $0.credits, priceVnd: $0.priceVnd) })
    }

    public func createPayment(requestId: String, productId: String) async throws(AppError) -> PaymentCheckout {
        let body = try await appErrorOf {
            try JSONCoding.encoder.encode(["requestId": requestId, "productId": productId])
        }
        let dto = try await client.send(HTTPRequest(.post, "v1/payments", body: body), as: CheckoutDTO.self)
        // SFSafariViewController chỉ mở được http(s), đưa scheme khác vào là crash.
        guard ["https", "http"].contains(dto.checkoutUrl.scheme?.lowercased()) else { throw .invalidData }
        return PaymentCheckout(payment: dto.payment.model, url: dto.checkoutUrl)
    }

    public func payment(id: String) async throws(AppError) -> Payment {
        try await client.send(HTTPRequest(.get, "v1/payments/\(id)"), as: PaymentResponseDTO.self).payment.model
    }

    public func transactions(cursor: String?) async throws(AppError) -> TransactionPage {
        var query = [URLQueryItem(name: "limit", value: String(Self.pageSize))]
        if let cursor { query.append(URLQueryItem(name: "cursor", value: cursor)) }
        let page = try await client.send(HTTPRequest(.get, "v1/me/transactions", query: query), as: PageDTO.self)
        return TransactionPage(
            items: page.items.map {
                StoreTransaction(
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
