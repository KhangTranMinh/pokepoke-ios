/// Tên màn gửi trong `screen_viewed` (api.md §15.3). Thêm màn mới phải có trong bảng ở server.
public enum ScreenName: String, CaseIterable, Sendable {
    case onboarding, login, home, explore, details, favourite, profile, sessions, quiz, chat, subscription, transactions, appearance,
        rewards, cart, collection
    case shop = "store"  // tên server đã chốt
    case creditHistory = "credit_history"
}
