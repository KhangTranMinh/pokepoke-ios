import AppearanceDomain
import Foundation
import Networking
import TestSupport
import Testing
import Types

@testable import AppearanceData

private func makeRepository(_ transport: FakeTransport, store: InMemoryKeyValueStore = InMemoryKeyValueStore())
    -> AppearanceRepositoryImpl
{
    let client = HTTPClient(
        baseURL: URL(fileURLWithPath: "/").appending(path: ""), transport: transport, headers: { [:] }, token: { "abc" },
        onUnauthorized: { _ in }, errorRules: serverErrorRules())
    return AppearanceRepositoryImpl(client: client, store: store)
}

/// Mẫu api.md §20.1, thêm id lạ và bỏ phần được hưởng.
private let sample = #"""
    { "selected": { "avatarPokemonId": 25, "frameId": "rainbow", "themeId": "fire", "iconId": "water" },
      "effective": { "avatarPokemonId": 25, "frameId": null, "themeId": null, "iconId": null },
      "avatarImageUrl": "https://dev.pokepoke-khang.duckdns.org/images/thumb/25.png",
      "options": {
        "frames": [ { "id": "basic", "requiredPlan": "monthly" }, { "id": "gold", "requiredPlan": "yearly" } ],
        "themes": [ { "id": "fire", "requiredPlan": "monthly" } ],
        "icons": [ { "id": "fire", "requiredPlan": "monthly" } ] } }
    """#

@Suite("Appearance repository (api.md §20)")
struct AppearanceRepositoryTests {
    @Test("reads selected and effective separately and keeps unknown ids")
    func read() async throws {
        let transport = FakeTransport()
        transport.on("GET v1/me/appearance", .json(status: 200, body: sample))
        let appearance = try await makeRepository(transport).appearance()
        #expect(
            appearance.selected
                == AppearanceSelection(avatarPokemonId: 25, frameId: "rainbow", themeId: "fire", iconId: "water"))
        #expect(appearance.effective == AppearanceSelection(avatarPokemonId: 25))
        #expect(appearance.avatarImageURL?.lastPathComponent == "25.png")
        #expect(appearance.frames.map(\.requiredPlan) == ["monthly", "yearly"])
    }

    @Test("PUT always sends the four fields, null for the default")
    func body() async throws {
        let transport = FakeTransport()
        transport.on("PUT v1/me/appearance", .json(status: 200, body: sample))
        let outcome = try await makeRepository(transport).update(
            AppearanceSelection(frameId: "rainbow", iconId: "water"))
        guard case .saved = outcome else { return #expect(Bool(false), "\(outcome)") }
        let body = try #require(transport.requests.first?.httpBody)
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(Set(json.keys) == ["avatarPokemonId", "frameId", "themeId", "iconId"])
        #expect(json["avatarPokemonId"] is NSNull && json["themeId"] is NSNull)
        #expect(json["frameId"] as? String == "rainbow" && json["iconId"] as? String == "water")
    }

    @Test("403 plan_required carries the plan")
    func planRequired() async throws {
        let transport = FakeTransport()
        transport.on(
            "PUT v1/me/appearance",
            .json(status: 403, body: #"{ "error": { "code": "plan_required", "requiredPlan": "yearly" } }"#))
        #expect(try await makeRepository(transport).update(AppearanceSelection()) == .planRequired("yearly"))
    }

    @Test("other errors keep the server code", arguments: [(404, "pokemon_not_found"), (403, "feature_disabled")])
    func errors(status: Int, code: String) async {
        let transport = FakeTransport()
        transport.on(
            "PUT v1/me/appearance", .json(status: status, body: #"{ "error": { "code": "\#(code)" } }"#))
        await #expect(throws: AppError.server(status: status, code: code)) {
            try await makeRepository(transport).update(AppearanceSelection())
        }
    }

    @Test("the saved copy belongs to one user")
    func saved() {
        let store = InMemoryKeyValueStore()
        let repository = makeRepository(FakeTransport(), store: store)
        let appearance = Appearance(
            selected: AppearanceSelection(themeId: "fire"), effective: AppearanceSelection(themeId: "fire"),
            themes: [AppearanceOption(id: "fire", requiredPlan: "monthly")])
        repository.saveAppearance(appearance, userId: "u1")
        #expect(repository.savedAppearance(userId: "u1") == appearance)
        #expect(repository.savedAppearance(userId: "u2") == nil)
        repository.clearSavedAppearance()
        #expect(repository.savedAppearance(userId: "u1") == nil)
    }
}
