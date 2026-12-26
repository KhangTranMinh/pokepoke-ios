import Foundation

/// Trang thanh toán đang mở (SFSafariViewController trong sheet ở RootView).
public struct CheckoutPage: Identifiable, Equatable, Sendable {
    public let id: String
    public let url: URL
    public init(id: String, url: URL) {
        self.id = id; self.url = url
    }
}
