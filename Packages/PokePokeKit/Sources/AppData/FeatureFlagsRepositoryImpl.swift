import Core
import Domain
import Foundation
import Networking

/// Cờ tính năng (api.md §13.1). Bản gần nhất và cờ ép lưu ở UserDefaults dạng JSON.
public struct FeatureFlagsRepositoryImpl: FeatureFlagsRepository {
    enum Key {
        static let values = "feature_flags.values"
        static let overrides = "feature_flags.overrides"
    }

    struct DTO: Decodable {
        let features: [String: Bool]
    }

    private let client: HTTPClient
    private let store: any KeyValueStore

    public init(client: HTTPClient, store: any KeyValueStore) {
        self.client = client
        self.store = store
    }

    public func fetch() async throws(AppError) -> [String: Bool] {
        try await client.send(HTTPRequest(.get, "v1/features"), as: DTO.self).features
    }

    public func cached() -> [String: Bool] { read(Key.values) }
    public func save(_ flags: [String: Bool]) { write(flags, Key.values) }
    public func overrides() -> [String: Bool] { read(Key.overrides) }
    public func saveOverrides(_ flags: [String: Bool]) { write(flags, Key.overrides) }

    private func read(_ key: String) -> [String: Bool] {
        guard let text = store.string(key) else { return [:] }
        return (try? JSONCoding.decoder.decode([String: Bool].self, from: Data(text.utf8))) ?? [:]
    }

    private func write(_ flags: [String: Bool], _ key: String) {
        let data = flags.isEmpty ? nil : try? JSONCoding.encoder.encode(flags)
        store.set(data.flatMap { String(data: $0, encoding: .utf8) }, key)
    }
}
