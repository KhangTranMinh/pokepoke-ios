import Foundation

struct TransactionPageDTO: Decodable {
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
