import UIKit

/// Có sheet / cover / alert / dialog nào đang hiện không. SwiftUI không cho biết điều này cho mọi màn.
enum PresentationProbe {
    @MainActor static func isPresenting() -> Bool {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .contains { $0.isKeyWindow && $0.rootViewController?.presentedViewController != nil }
    }
}
