import Types

public protocol HeartbeatRepository: Sendable {
    func installationId() async -> String
    func lastSent() async -> HeartbeatRecord?
    func send(_ info: HeartbeatDeviceInfo, installationId: String) async throws(AppError)
    func saveLastSent(_ record: HeartbeatRecord) async
}
