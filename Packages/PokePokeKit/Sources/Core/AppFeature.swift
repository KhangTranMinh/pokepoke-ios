/// Tính năng bật / tắt từ server (api.md §13). `rawValue` là key trong `GET v1/features`.
public enum AppFeature: String, CaseIterable, Sendable {
    case creditBalance = "credit_balance"
    case eventTracking = "event_tracking"
    case crossPlatformDemo = "cross_platform_demo"
    case quiz, chatbot, rewards, collection, topup, subscription, appearance, inapp
}
