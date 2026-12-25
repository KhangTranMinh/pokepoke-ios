import Core
import Domain
import Foundation
import Networking

/// Heartbeat (api.md §11). Installation id + lần gửi cuối lưu ở UserDefaults (plan.md §7): gỡ app → id mới.
public struct HeartbeatRepositoryImpl: HeartbeatRepository {
    enum Key {
        static let installationId = "heartbeat.installation_id"
        static let lastSentAt = "heartbeat.last_sent_at"
        static let lastSentSignature = "heartbeat.last_sent_signature"
    }

    struct HeartbeatBody: Encodable {
        let installationId: String
        let platform = "ios"
        let flavor: String
        let appVersion: String
        let buildNumber: Int
        let osVersion: String
        let deviceModel: String
        let locale: String
        let pushEnabled: Bool
    }

    private let client: HTTPClient
    private let store: any KeyValueStore

    public init(client: HTTPClient, store: any KeyValueStore) {
        self.client = client
        self.store = store
    }

    public func installationId() async -> String { Self.installationId(in: store) }

    /// Một id cho mỗi bản cài, dùng chung cho heartbeat và header `X-Installation-Id`. Chưa có → sinh và lưu.
    public static func installationId(in store: any KeyValueStore) -> String {
        if let id = store.string(Key.installationId), !id.isEmpty { return id }
        let id = UUID().uuidString.lowercased()
        store.set(id, Key.installationId)
        return id
    }

    public func lastSent() async -> HeartbeatRecord? {
        guard let seconds = store.string(Key.lastSentAt).flatMap(Double.init),
            let signature = store.string(Key.lastSentSignature)
        else { return nil }
        return HeartbeatRecord(sentAt: Date(timeIntervalSince1970: seconds), signature: signature)
    }

    public func send(_ info: HeartbeatDeviceInfo, installationId: String) async throws(AppError) {
        let body = try await appErrorOf {
            try JSONCoding.encoder.encode(
                HeartbeatBody(
                    installationId: installationId, flavor: info.flavor, appVersion: info.appVersion,
                    buildNumber: info.buildNumber, osVersion: info.osVersion, deviceModel: info.deviceModel,
                    locale: info.locale, pushEnabled: info.pushEnabled))
        }
        try await client.send(HTTPRequest(.post, "v1/heartbeat", body: body))
    }

    public func saveLastSent(_ record: HeartbeatRecord) async {
        store.set(String(record.sentAt.timeIntervalSince1970), Key.lastSentAt)
        store.set(record.signature, Key.lastSentSignature)
    }
}
