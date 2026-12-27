import Foundation

/// Tin đang trên màn; `imageData` nil = không có ảnh hoặc ảnh không tải được.
public struct PresentedInAppMessage: Equatable, Sendable {
    public let message: InAppMessage
    public let imageData: Data?

    public init(message: InAppMessage, imageData: Data?) {
        self.message = message
        self.imageData = imageData
    }
}
