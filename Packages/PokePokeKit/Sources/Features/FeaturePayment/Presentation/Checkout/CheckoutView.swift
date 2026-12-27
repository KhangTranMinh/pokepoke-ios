import SafariServices
import SwiftUI

/// Trang thanh toán trong SFSafariViewController (không webview). Trang không gọi lại app.
/// Vuốt sheet xuống và nút Done đều kết thúc ở `onDismiss` của sheet.
public struct CheckoutView: UIViewControllerRepresentable {
    let url: URL
    let done: () -> Void

    public init(url: URL, done: @escaping () -> Void) {
        self.url = url
        self.done = done
    }

    public func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    public func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.dismissButtonStyle = .done
        controller.delegate = context.coordinator
        return controller
    }

    public func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}

    public final class Coordinator: NSObject, SFSafariViewControllerDelegate {
        private let done: () -> Void

        init(done: @escaping () -> Void) { self.done = done }

        public func safariViewControllerDidFinish(_ controller: SFSafariViewController) { done() }
    }
}
