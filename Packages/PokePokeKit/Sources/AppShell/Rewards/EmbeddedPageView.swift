import SwiftUI

/// Giữ trang nhúng đúng một lần cho tới khi SwiftUI gỡ view (bị màn khác đè lên thì vẫn còn).
struct EmbeddedPageView: UIViewControllerRepresentable {
    let make: @MainActor () -> EmbeddedPage
    let closed: @MainActor () -> Void

    func makeUIViewController(context: Context) -> EmbeddedPageController {
        EmbeddedPageController(page: make(), closed: closed)
    }

    func updateUIViewController(_ controller: EmbeddedPageController, context: Context) {}

    static func dismantleUIViewController(_ controller: EmbeddedPageController, coordinator: ()) {
        controller.close()
    }
}
