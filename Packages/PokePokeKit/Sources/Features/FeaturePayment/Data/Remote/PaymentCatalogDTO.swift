import Foundation

struct PaymentCatalogDTO: Decodable {
    struct Pack: Decodable {
        let id: String
        let credits: Int
        let priceVnd: Int
    }
    struct Plan: Decodable {
        let id: String
        let priceVnd: Int
    }
    struct Benefit: Decodable {
        struct Values: Decodable {
            let free: Int
            let monthly: Int
            let yearly: Int
        }
        let key: String
        let platforms: [String]?
        /// nil = dạng lạ (quyền lợi mới): bỏ dòng đó, không làm hỏng cả cửa hàng.
        let values: Values?

        private enum CodingKeys: CodingKey { case key, platforms, values }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            key = try container.decode(String.self, forKey: .key)
            platforms = try? container.decode([String].self, forKey: .platforms)
            values = try? container.decode(Values.self, forKey: .values)
        }
    }
    let creditPacks: [Pack]
    let plans: [Plan]?
    let benefits: [Benefit]?
}
