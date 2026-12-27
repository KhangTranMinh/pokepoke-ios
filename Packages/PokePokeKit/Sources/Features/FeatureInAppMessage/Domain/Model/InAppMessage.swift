import Foundation

public struct InAppMessage: Equatable, Sendable, Identifiable {
    public let id: String
    public let template: InAppMessageTemplate
    public let title: String
    public let body: String
    public let imageURL: URL?
    public let buttonText: String
    /// Phần sau `<scheme>://`; nil = nút chỉ đóng.
    public let link: String?
    public let expiresAt: Date

    public init(
        id: String, template: InAppMessageTemplate = .popup, title: String, body: String, imageURL: URL? = nil,
        buttonText: String, link: String? = nil, expiresAt: Date
    ) {
        self.id = id; self.template = template; self.title = title; self.body = body; self.imageURL = imageURL
        self.buttonText = buttonText; self.link = link; self.expiresAt = expiresAt
    }
}
