import AppearanceDomain
import Foundation
import Networking
import Storage
import Types

/// docs backend. Bản gần nhất lưu ở UserDefaults dạng JSON.
public struct AppearanceRepositoryImpl: AppearanceRepository {
    static let savedKey = "appearance.saved"
    private static let path = "v1/me/appearance"

    private let client: HTTPClient
    private let store: any KeyValueStore

    public init(client: HTTPClient, store: any KeyValueStore) {
        self.client = client
        self.store = store
    }

    public func appearance() async throws(AppError) -> Appearance {
        try await client.send(HTTPRequest(.get, Self.path), as: AppearanceDTO.self).model
    }

    public func update(_ selection: AppearanceSelection) async throws(AppError) -> AppearanceUpdateOutcome {
        let body = try await appErrorOf { try JSONCoding.encoder.encode(AppearanceRequestDTO(selection: selection)) }
        // sendRaw: `403 plan_required` có `requiredPlan` trong body lỗi.
        let response = try await client.sendRaw(HTTPRequest(.put, Self.path, body: body))
        if (200..<300).contains(response.status) {
            let dto = try await appErrorOf { try JSONCoding.decoder.decode(AppearanceDTO.self, from: response.body) }
            return .saved(dto.model)
        }
        let error = (try? JSONCoding.decoder.decode(AppearanceErrorDTO.self, from: response.body))?.error
        if response.status == 403, error?.code == "plan_required" { return .planRequired(error?.requiredPlan) }
        // `pokemon_not_found` là 404 nhưng có chữ riêng: giữ mã.
        throw .server(status: response.status, code: error?.code)
    }

    public func savedAppearance(userId: String) -> Appearance? {
        guard let text = store.string(Self.savedKey),
            let saved = try? JSONCoding.decoder.decode(SavedAppearance.self, from: Data(text.utf8)),
            saved.userId == userId
        else { return nil }
        return saved.appearance
    }

    public func saveAppearance(_ appearance: Appearance, userId: String) {
        let data = try? JSONCoding.encoder.encode(SavedAppearance(userId: userId, appearance: appearance))
        store.set(data.flatMap { String(data: $0, encoding: .utf8) }, Self.savedKey)
    }

    public func clearSavedAppearance() { store.set(nil, Self.savedKey) }
}
