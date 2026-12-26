import Foundation

struct FeatureFlagsDTO: Decodable {
    let features: [String: Bool]
}
