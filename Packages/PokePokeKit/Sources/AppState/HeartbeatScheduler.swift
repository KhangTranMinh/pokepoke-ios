import Core
import Domain
import Foundation
import os

/// Quyết định khi nào gửi heartbeat (api.md §11.2): cùng signature trong vòng 15 phút thì bỏ qua;
/// đổi user / ngôn ngữ / quyền notification thì gửi ngay. Đang gửi thì bỏ qua (không xếp hàng).
@MainActor @Observable   // không cần quan sát, nhưng giữ @MainActor cho đơn giản
public final class HeartbeatScheduler {
    public static let minimumInterval: TimeInterval = 15 * 60

    private let repository: any HeartbeatRepository
    private let now: @Sendable () -> Date
    private var isSending = false
    private let log = Logger(subsystem: "pokepoke", category: "Heartbeat")

    public init(repository: any HeartbeatRepository, now: @escaping @Sendable () -> Date = Date.init) {
        self.repository = repository
        self.now = now
    }

    /// Gửi nếu cần. Đang gửi → bỏ qua (không xếp hàng). Lỗi → log, không lưu lastSent.
    public func trigger(info: HeartbeatDeviceInfo, userId: String?) async {
        guard !isSending else { return }
        isSending = true                                  // đặt trước await đầu tiên: hai trigger chồng nhau chỉ một lần gửi
        defer { isSending = false }
        let signature = "\(userId ?? "null")|\(info.locale)|\(info.pushEnabled)"
        let sentAt = now()
        if let last = await repository.lastSent(), last.signature == signature {
            let elapsed = sentAt.timeIntervalSince(last.sentAt)
            if elapsed >= 0, elapsed < Self.minimumInterval { return }
        }
        do throws(AppError) {
            try await repository.send(info, installationId: await repository.installationId())
            await repository.saveLastSent(HeartbeatRecord(sentAt: sentAt, signature: signature))
        } catch {
            log.error("Heartbeat lỗi: \(String(describing: error))")
        }
    }
}
