import Foundation
import InAppMessageDomain
import Networking
import Storage
import Types

/// docs backend. Lịch sử theo user ở UserDefaults dạng JSON.
public struct InAppMessageRepositoryImpl: InAppMessageRepository {
    private static let messagesPath = "v1/me/inapp-messages"
    private static let preferencesPath = "v1/me/message-preferences"

    private let client: HTTPClient
    private let store: any KeyValueStore
    private let images: URLSession

    public init(client: HTTPClient, store: any KeyValueStore) {
        self.client = client
        self.store = store
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForResource = 5  // ảnh chậm thì hiện tin không ảnh
        images = URLSession(configuration: configuration)
    }

    public func messages() async throws(AppError) -> [InAppMessage] {
        try await client.send(HTTPRequest(.get, Self.messagesPath), as: InAppMessageListDTO.self).items.compactMap(\.model)
    }

    public func send(_ pending: PendingInAppMessageAction) async throws(AppError) {
        let body = try await appErrorOf { try JSONCoding.encoder.encode(InAppMessageActionDTO(action: pending.action)) }
        // Id do server cấp; mã hóa để một id lạ không đổi được đường dẫn.
        let id = pending.messageId.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(["-"])) ?? ""
        try await client.send(HTTPRequest(.post, "\(Self.messagesPath)/\(id)/actions", body: body))
    }

    public func image(at url: URL) async -> Data? {
        guard let (data, response) = try? await images.data(from: url),
            (response as? HTTPURLResponse)?.statusCode == 200
        else { return nil }
        return data
    }

    public func promotionsEnabled() async throws(AppError) -> Bool {
        try await client.send(HTTPRequest(.get, Self.preferencesPath), as: MessagePreferenceDTO.self).promotions
    }

    public func setPromotionsEnabled(_ enabled: Bool) async throws(AppError) -> Bool {
        let body = try await appErrorOf { try JSONCoding.encoder.encode(MessagePreferenceDTO(promotions: enabled)) }
        return try await client.send(HTTPRequest(.put, Self.preferencesPath, body: body), as: MessagePreferenceDTO.self)
            .promotions
    }

    public func history(userId: String) -> InAppMessageHistory {
        store.string(Self.key(userId)).flatMap { try? JSONCoding.decoder.decode(InAppMessageHistory.self, from: Data($0.utf8)) }
            ?? InAppMessageHistory()
    }

    public func saveHistory(_ history: InAppMessageHistory, userId: String) {
        let data = try? JSONCoding.encoder.encode(history)
        store.set(data.flatMap { String(data: $0, encoding: .utf8) }, Self.key(userId))
    }

    private static func key(_ userId: String) -> String { "inappmessage.history.\(userId)" }
}
