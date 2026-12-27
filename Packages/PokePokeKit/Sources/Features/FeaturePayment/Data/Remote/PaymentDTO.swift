import Foundation
import PaymentDomain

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
