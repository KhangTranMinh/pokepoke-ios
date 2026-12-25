import Domain
import Foundation
import Observation
import Types
import os

/// Theo dõi hành vi (api.md §15): phiên sử dụng, `seq`, hàng chờ và việc gửi. Không ghi log nội dung sự kiện.
@MainActor @Observable
public final class EventTracker {
    /// Theo cờ `event_tracking`.
    public enum Availability: Sendable {
        case on
        /// Chưa từng tải được cờ (lần chạy đầu): ghi vào hàng chờ nhưng chưa gửi.
        case unknown
        /// Xóa hàng chờ, ngừng ghi.
        case off
    }

    public static let capacity = 500
    public static let sendThreshold = 20
    public static let sendInterval: Duration = .seconds(30)
    public static let newSessionAfter: TimeInterval = 30 * 60

    /// Công tắc ở tab Me.
    public private(set) var isSharingEnabled: Bool

    @ObservationIgnored private let repository: any EventRepository
    @ObservationIgnored private let header: UsageSessionID
    @ObservationIgnored private let availability: @MainActor () -> Availability
    @ObservationIgnored private let currentUserId: @MainActor () -> String?
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private var sessionId = ""
    @ObservationIgnored private var seq = 0
    @ObservationIgnored private var backgroundedAt: Date?
    /// Chuỗi ghi / xóa hàng chờ: chạy đúng thứ tự gọi.
    @ObservationIgnored private var writes: Task<Void, Never>?
    @ObservationIgnored private var sending: Task<Void, Never>?
    /// Lần gửi trước lỗi: đủ 20 sự kiện cũng chờ timer, không thử lại ở mỗi sự kiện.
    @ObservationIgnored private var lastSendFailed = false
    private let log = Logger(subsystem: "pokepoke", category: "Events")

    /// Tạo = khởi động app: mở phiên mới và ghi `app_opened`.
    public init(
        repository: any EventRepository, sessionId header: UsageSessionID,
        availability: @escaping @MainActor () -> Availability,
        userId: @escaping @MainActor () -> String?, now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.repository = repository
        self.header = header
        self.availability = availability
        currentUserId = userId
        self.now = now
        isSharingEnabled = !repository.isSharingDisabled()
        availabilityChanged()
        startSession()
    }

    public func screenViewed(_ screen: AppScreen, pokemonId: Int? = nil) {
        record(.screenViewed, screen: screen, pokemonId: screen == .details ? pokemonId : nil)
    }

    public func pushOpened(topic: String) { record(.pushOpened, topic: topic) }

    /// Khởi động, quay lại sau 30 phút, sau đăng xuất: phiên mới, `seq` lại từ 1.
    public func startSession() {
        backgroundedAt = nil
        seq = 0
        guard isSharingEnabled else { return header.set(nil) }
        sessionId = UUID().uuidString.lowercased()
        header.set(sessionId)
        record(.appOpened)
    }

    public func enterBackground() { backgroundedAt = now() }

    public func enterForeground() {
        startSessionIfExpired()
        backgroundedAt = nil
    }

    /// Cờ vừa đổi.
    public func availabilityChanged() {
        if availability() == .off { clearQueue() }
    }

    public func setSharing(_ enabled: Bool) {
        guard enabled != isSharingEnabled else { return }
        isSharingEnabled = enabled
        repository.setSharingDisabled(!enabled)
        if enabled {
            startSession()
        } else {
            header.set(nil)
            clearQueue()
        }
    }

    /// Gửi hết hàng chờ. Đang gửi → chờ chung lần đó (chỉ một lần gửi tại một thời điểm).
    public func flush() async {
        if let sending { return await sending.value }
        let task = Task {
            await sendAll()
            sending = nil
        }
        sending = task
        await task.value
    }

    /// Mỗi 30 giây khi đang mở app; huỷ task gọi hàm này để dừng (lần gửi đang chạy không bị huỷ).
    public func runPeriodicSend(interval: Duration = EventTracker.sendInterval) async {
        while !Task.isCancelled {
            do { try await Task.sleep(for: interval) } catch { return }
            await flush()
        }
    }

    /// Test chờ việc ghi / xóa hàng chờ xong.
    public func settle() async {
        await writes?.value
        await sending?.value
    }

    private func startSessionIfExpired() {
        guard let backgroundedAt, now().timeIntervalSince(backgroundedAt) >= Self.newSessionAfter else { return }
        startSession()
    }

    private func record(_ name: UsageEventName, screen: AppScreen? = nil, pokemonId: Int? = nil, topic: String? = nil) {
        // Bấm notification / deeplink có thể tới trước khi scene kịp báo foreground.
        startSessionIfExpired()
        guard isSharingEnabled, availability() != .off else { return }
        seq += 1
        let event = UsageEvent(
            id: UUID().uuidString.lowercased(), name: name, sessionId: sessionId, seq: seq, occurredAt: now(),
            userId: currentUserId(), screen: screen, pokemonId: pokemonId, topic: topic)
        write { [weak self, repository] in
            await repository.add(event, capacity: Self.capacity)
            guard await repository.pending().count >= Self.sendThreshold, let self, !lastSendFailed else { return }
            Task { await self.flush() }  // không chờ tại đây: flush chờ chính chuỗi ghi này
        }
    }

    private func clearQueue() {
        write { [repository] in await repository.clear() }
    }

    private func write(_ operation: @escaping @MainActor () async -> Void) {
        let previous = writes
        writes = Task {
            await previous?.value
            await operation()
        }
    }

    private func sendAll() async {
        lastSendFailed = false
        // Đã gửi trong lượt này: không bao giờ gửi lại ngay, kể cả khi xóa hỏng.
        var handled: Set<String> = []
        while true {
            await writes?.value
            let pending = await repository.pending().filter { !handled.contains($0.id) }
            guard isSharingEnabled, availability() == .on, let oldest = pending.first else { return }
            let userId = currentUserId()
            // Kèm Bearer: của user đang đăng nhập, hoặc chưa có user của phiên hiện tại (api.md §15.5).
            func usesToken(_ event: UsageEvent) -> Bool {
                guard let userId else { return false }
                return event.userId == userId || (event.userId == nil && event.sessionId == sessionId)
            }
            let authorized = usesToken(oldest)
            let batch = repository.batch(from: pending.filter { usesToken($0) == authorized })
            guard !batch.isEmpty else { return }
            do throws(AppError) {
                try await repository.send(batch, authorized: authorized)
            } catch {
                switch error {
                case .server(status: 403, code: "feature_disabled"):
                    return clearQueue()
                case .server(status: 400, _), .server(status: 413, _):
                    break  // gửi lại cũng vẫn sai: bỏ
                default:
                    lastSendFailed = true
                    log.error("gửi sự kiện lỗi: \(String(describing: error))")
                    return
                }
            }
            let ids = batch.map(\.id)
            handled.formUnion(ids)
            guard await repository.delete(ids: ids) else { return }
        }
    }
}
