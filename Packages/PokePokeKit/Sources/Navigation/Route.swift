import FlagDomain
import Types

/// Màn được push trong một tab.
public enum Route: Hashable, Sendable {
    case details(pokemonId: Int)
    case sessions
    /// Trang Credit: số dư, nạp, lối vào lịch sử.
    case credit
    case creditHistory
    case quiz
    case chatbot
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
        case .details, .sessions, .credit, .creditHistory, .quiz, .chatbot, .subscription, .transactions, .appearance,
            .rewards, .rewardsCart, .collection:
            true
        }
    }

    /// Cờ che màn này (docs backend): mở được khi một trong các cờ bật; rỗng = luôn mở được.
    /// Route mới của Phase 3 khai cờ ở đây.
    public var features: [AppFeature] {
        switch self {
        case .details, .sessions, .transactions: []
        case .credit: [.creditBalance, .topup]
        case .creditHistory: [.creditBalance]
        case .quiz: [.quiz]
        case .chatbot: [.chatbot]
        case .subscription: [.subscription]
        case .appearance: [.appearance]
        case .rewards, .rewardsCart: [.rewards]
        case .collection: [.collection]
        }
    }
}
