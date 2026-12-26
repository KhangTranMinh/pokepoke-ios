import Foundation
import HeartbeatDomain
import Types

// Fake repository cho test ViewModel / store. MainActor: test (@MainActor) đặt kết quả rồi gọi, không cần await.
// Method async của class MainActor thỏa được requirement async của protocol Sendable.

@MainActor
public final class FakeHeartbeatRepository: HeartbeatRepository {
    public var id = "install-1"
    public var last: HeartbeatRecord?
    public var sendError: AppError?
    public private(set) var sent: [(info: HeartbeatDeviceInfo, installationId: String)] = []
    public private(set) var saved: [HeartbeatRecord] = []

    public nonisolated init() {}

    public func installationId() async -> String { id }
    public func lastSent() async -> HeartbeatRecord? { last }

    public func send(_ info: HeartbeatDeviceInfo, installationId: String) async throws(AppError) {
        sent.append((info, installationId))
        await Task.yield()  // để test có thể gọi trigger chồng nhau
        if let sendError { throw sendError }
    }

    public func saveLastSent(_ record: HeartbeatRecord) async {
        saved.append(record)
        last = record
    }
}
