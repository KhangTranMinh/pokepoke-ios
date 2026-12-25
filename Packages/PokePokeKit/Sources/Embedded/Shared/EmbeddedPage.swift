import UIKit

/// Trang nhúng đã dựng. `close` huỷ request đang chạy, gọi khi trang bị gỡ khỏi stack.
public struct EmbeddedPage {
    public let controller: UIViewController
    public let close: @MainActor () -> Void

    public init(controller: UIViewController, close: @escaping @MainActor () -> Void) {
        self.controller = controller
        self.close = close
    }
}
