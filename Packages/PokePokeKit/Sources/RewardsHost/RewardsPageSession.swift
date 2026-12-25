import Networking
import Observation

/// Vì sao trang đóng.
public enum RewardsCloseReason: Equatable, Sendable {
    /// Nút đóng của trang.
    case userClosed
    /// Mất phiên (đăng xuất, 401): nơi mở trang hiện Login.
    case sessionLost
    /// App chính chặn (vd. bắt buộc cập nhật).
    case blocked
}

/// Vòng đời một lần mở trang: cầu nối, lý do đóng từ phía app, đóng đúng một lần. Không chứa UI.
@MainActor
final class RewardsPageSession {
    let bridge: RewardsBridge
    private let interruption: @MainActor () -> RewardsCloseReason?
    private let onClose: @MainActor (RewardsCloseReason) -> Void
    private var isClosed = false

    /// - interruption: đọc thuộc tính `@Observable`; khác nil thì đóng trang.
    init(
        client: HTTPClient, interruption: @escaping @MainActor () -> RewardsCloseReason?,
        onClose: @escaping @MainActor (RewardsCloseReason) -> Void
    ) {
        bridge = RewardsBridge(client: client)
        self.interruption = interruption
        self.onClose = onClose
    }

    func observeInterruption() {
        guard !isClosed else { return }
        let reason = withObservationTracking {
            interruption()
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeInterruption() }
        }
        if let reason { close(reason) }
    }

    func close(_ reason: RewardsCloseReason) {
        guard !isClosed else { return }
        isClosed = true
        bridge.close()
        onClose(reason)
    }

    /// Trang bị gỡ mà không qua `close` (vd. nơi mở tự dismiss): chỉ huỷ request.
    func pageDisappeared() {
        isClosed = true
        bridge.close()
    }
}
