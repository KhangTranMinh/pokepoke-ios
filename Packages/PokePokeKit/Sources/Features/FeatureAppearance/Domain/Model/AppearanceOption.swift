/// Một mục chọn được và gói nhỏ nhất mở nó ("monthly" / "yearly").
public struct AppearanceOption: Equatable, Sendable, Codable {
    public let id: String
    public let requiredPlan: String

    public init(id: String, requiredPlan: String) {
        self.id = id; self.requiredPlan = requiredPlan
    }
}
