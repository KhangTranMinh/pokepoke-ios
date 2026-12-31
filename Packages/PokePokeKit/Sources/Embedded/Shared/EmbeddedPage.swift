import DesignSystem
import UIKit

/// Trang nhúng đã dựng. `close` huỷ request đang chạy, gọi khi trang bị gỡ khỏi stack.
public struct EmbeddedPage {
    public let controller: UIViewController
    public let close: @MainActor () -> Void

    /// Giao diện hệ đang hưởng (docs backend), gọi mỗi khi SwiftUI cập nhật.
    public let apply: @MainActor (PokeTheme) -> Void

    public init(
        controller: UIViewController, close: @escaping @MainActor () -> Void,
        apply: @escaping @MainActor (PokeTheme) -> Void = { _ in }
    ) {
        self.controller = controller
        self.close = close
        self.apply = apply
    }
}
