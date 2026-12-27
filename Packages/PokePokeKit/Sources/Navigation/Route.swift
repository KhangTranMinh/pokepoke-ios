import FlagDomain
import Types

/// Màn được push trong một tab.
public enum Route: Hashable, Sendable {
    case details(pokemonId: Int)
    case sessions
    case creditHistory
    case quiz
    case chat
    case shop
    case subscription
    case transactions
    case appearance
    /// Kho quà (trang CMP, I29): hai điểm vào của cùng một trang.
    case rewards
    case rewardsCart
    case collection

    public var isRewards: Bool { self == .rewards || self == .rewardsCart }

    /// Cần đăng nhập trước khi mở (giống app Android).
    public var requiresLogin: Bool {
        switch self {
        case .details, .sessions, .creditHistory, .quiz, .chat, .shop, .subscription, .transactions, .appearance, .rewards, .rewardsCart,
            .collection:
            true
        }
    }

    /// Cờ che màn này (api.md §13); nil = luôn mở được. Route mới của Phase 3 khai cờ ở đây.
    public var feature: AppFeature? {
        switch self {
        case .details, .sessions, .transactions: nil
        case .creditHistory: .creditBalance
        case .quiz: .quiz
        case .chat: .chatbot
        case .shop: .topup
        case .subscription: .subscription
        case .appearance: .appearance
        case .rewards, .rewardsCart: .rewards
        case .collection: .collection
        }
    }
}
