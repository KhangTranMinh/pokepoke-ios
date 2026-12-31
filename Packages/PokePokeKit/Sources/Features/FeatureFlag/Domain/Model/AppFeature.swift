/// Tính năng bật / tắt từ server (docs backend). `rawValue` là key trong `GET v1/features`.
public enum AppFeature: String, CaseIterable, Sendable {
    case creditBalance = "credit_balance"
    case eventTracking = "event_tracking"
    case quiz, chatbot, rewards, collection, topup, subscription, appearance
    case inAppMessage = "inapp_message"
}
