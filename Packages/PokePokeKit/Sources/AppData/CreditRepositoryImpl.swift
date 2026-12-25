import Core
import Domain
import Foundation
import Networking

/// Credit (api.md §14). Số dư gần nhất lưu ở UserDefaults dạng JSON, kèm userId của chủ.
public struct CreditRepositoryImpl: CreditRepository {
    static let pageSize = 20
    static let savedKey = "credit.balance"

    struct BalanceDTO: Decodable {
        let balance: Int
    }

    struct PageDTO: Decodable {
        struct Entry: Decodable {
            let id: Int
            let amount: Int
            let balanceAfter: Int
            let reason: String
            let createdAt: Date
        }
        let items: [Entry]
        let nextCursor: String?
    }

    struct Saved: Codable {
        let userId: String
        let balance: Int
    }

    private let client: HTTPClient
    private let store: any KeyValueStore

    public init(client: HTTPClient, store: any KeyValueStore) {
        self.client = client
        self.store = store
    }

    public func balance() async throws(AppError) -> Int {
        try await client.send(HTTPRequest(.get, "v1/me/credit"), as: BalanceDTO.self).balance
    }

    public func entries(cursor: String?) async throws(AppError) -> CreditPage {
        var query = [URLQueryItem(name: "limit", value: String(Self.pageSize))]
        if let cursor { query.append(URLQueryItem(name: "cursor", value: cursor)) }
        let page = try await client.send(HTTPRequest(.get, "v1/me/credit/entries", query: query), as: PageDTO.self)
        return CreditPage(
            items: page.items.map {
                CreditEntry(
                    id: $0.id, amount: $0.amount, balanceAfter: $0.balanceAfter,
                    reason: CreditReason(rawValue: $0.reason) ?? .other, createdAt: $0.createdAt)
            },
            nextCursor: page.nextCursor)
    }

    public func savedBalance(userId: String) -> Int? {
        guard let text = store.string(Self.savedKey),
            let saved = try? JSONCoding.decoder.decode(Saved.self, from: Data(text.utf8)), saved.userId == userId
        else { return nil }
        return saved.balance
    }

    public func saveBalance(_ balance: Int, userId: String) {
        let data = try? JSONCoding.encoder.encode(Saved(userId: userId, balance: balance))
        store.set(data.flatMap { String(data: $0, encoding: .utf8) }, Self.savedKey)
    }

    public func clearSavedBalance() { store.set(nil, Self.savedKey) }
}
