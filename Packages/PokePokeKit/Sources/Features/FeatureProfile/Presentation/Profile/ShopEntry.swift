/// Hàng cửa hàng ở tab Me dẫn tới đâu, theo cờ `topup` / `subscription`.
public enum ShopEntry: Equatable, Sendable {
    case credits, subscription, all

    var titleKey: String {
        switch self {
        case .credits: "profile_shop"
        case .subscription: "profile_subscription"
        case .all: "profile_shop_all"
        }
    }

    var systemImage: String { self == .subscription ? "star.circle" : "cart" }
}
