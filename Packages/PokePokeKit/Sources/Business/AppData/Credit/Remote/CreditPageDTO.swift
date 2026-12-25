import Foundation

struct CreditPageDTO: Decodable {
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
