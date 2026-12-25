import PokePokeRewards
import Synchronization

/// `HostCallbacks` của trang: chuyển về MainActor, không chuyển nữa sau khi trang đóng.
///
/// Kotlin giữ object này tới khi GC: `close()` bỏ luôn closure để không giữ gì của app.
final class RewardsCallbacks: NSObject, HostCallbacks, Sendable {
    private struct Handlers: Sendable {
        let close: @MainActor @Sendable () -> Void
        let openTopup: @MainActor @Sendable () -> Void
        let creditChanged: @MainActor @Sendable (Int) -> Void
        let screenViewed: @MainActor @Sendable (String) -> Void
    }

    private let handlers: Mutex<Handlers?>

    init(
        close: @escaping @MainActor @Sendable () -> Void, openTopup: @escaping @MainActor @Sendable () -> Void,
        creditChanged: @escaping @MainActor @Sendable (Int) -> Void,
        screenViewed: @escaping @MainActor @Sendable (String) -> Void
    ) {
        handlers = Mutex(
            Handlers(close: close, openTopup: openTopup, creditChanged: creditChanged, screenViewed: screenViewed))
    }

    func close() {
        handlers.withLock { $0 = nil }
    }

    func onClose() { run { $0.close() } }
    func onOpenTopup() { run { $0.openTopup() } }

    func onCreditChanged(balance: Int32) {
        let balance = Int(balance)
        run { $0.creditChanged(balance) }
    }

    func onScreenViewed(screen: String) { run { $0.screenViewed(screen) } }

    /// Hàng đợi của MainActor giữ đúng thứ tự gọi.
    private func run(_ action: @escaping @MainActor @Sendable (Handlers) -> Void) {
        Task { @MainActor in
            if let handlers = handlers.withLock({ $0 }) { action(handlers) }
        }
    }
}
