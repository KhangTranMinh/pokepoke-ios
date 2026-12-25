import UIKit

/// Chạy một việc ngắn khi app vừa xuống nền.
@MainActor public protocol BackgroundTaskRunner {
    func run(_ operation: @escaping @MainActor () async -> Void)
}

/// Xin thêm thời gian nền (`beginBackgroundTask`) cho tới khi việc xong hoặc hệ thống đòi lại.
public struct LiveBackgroundTaskRunner: BackgroundTaskRunner {
    public nonisolated init() {}

    public func run(_ operation: @escaping @MainActor () async -> Void) {
        let token = Token()
        token.identifier = UIApplication.shared.beginBackgroundTask(withName: "events") { token.end() }
        Task {
            await operation()
            token.end()
        }
    }

    private final class Token {
        var identifier = UIBackgroundTaskIdentifier.invalid

        func end() {
            guard identifier != .invalid else { return }
            UIApplication.shared.endBackgroundTask(identifier)
            identifier = .invalid
        }
    }
}
