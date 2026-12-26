import Foundation

struct StoreCatalogDTO: Decodable {
    struct Pack: Decodable {
        let id: String
        let credits: Int
        let priceVnd: Int
    }
    let creditPacks: [Pack]
}
