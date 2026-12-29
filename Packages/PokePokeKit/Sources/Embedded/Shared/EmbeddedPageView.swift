import DesignSystem
import SwiftUI

/// Giữ trang nhúng đúng một lần cho tới khi SwiftUI gỡ view (bị màn khác đè lên thì vẫn còn).
public struct EmbeddedPageView: UIViewControllerRepresentable {
    let make: @MainActor () -> EmbeddedPage
    let closed: @MainActor () -> Void
    @Environment(\.pokeTheme) private var theme

    public init(make: @escaping @MainActor () -> EmbeddedPage, closed: @escaping @MainActor () -> Void) {
        self.make = make
        self.closed = closed
    }

    public func makeUIViewController(context: Context) -> EmbeddedPageController {
        EmbeddedPageController(page: make(), closed: closed)
    }

    public func updateUIViewController(_ controller: EmbeddedPageController, context: Context) {
        controller.apply(theme: theme)
    }

    public static func dismantleUIViewController(_ controller: EmbeddedPageController, coordinator: ()) {
        controller.close()
    }
}
