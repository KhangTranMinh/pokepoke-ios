import Foundation

struct PaymentCheckoutDTO: Decodable {
    let payment: PaymentDTO
    let checkoutUrl: URL
}
