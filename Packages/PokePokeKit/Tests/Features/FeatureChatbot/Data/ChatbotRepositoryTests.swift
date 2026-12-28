import ChatbotData
import ChatbotDomain
import Foundation
import Networking
import TestSupport
import Testing
import Types

private func makeRepository(_ transport: FakeTransport) -> ChatbotRepositoryImpl {
    let client = HTTPClient(
        baseURL: URL(fileURLWithPath: "/").appending(path: ""), transport: transport, headers: { [:] }, token: { "abc" },
        onUnauthorized: { _ in }, errorRules: serverErrorRules())
    return ChatbotRepositoryImpl(client: client)
}

private func item(_ id: Int, _ name: String) -> String {
    let base = "https://dev.pokepoke-khang.duckdns.org/images"
    return
        #"{ "id": \#(id), "name": "\#(name)", "imageUrl": "\#(base)/artwork/\#(id).png", "thumbnailUrl": "\#(base)/thumb/\#(id).png", "types": ["electric"] }"#
}

private func reply(bubbles: String, actions: String = "[]", cost: Int = 1) -> String {
    #"""
    { "intent": "evolution", "bubbles": [\#(bubbles)], "suggestions": ["Chỉ số Pikachu"], "actions": \#(actions),
      "context": "eyJwIjoyNX0", "creditCost": \#(cost), "creditBalance": 19 }
    """#
}

private func send(_ body: String, status: Int = 200) async throws -> ChatbotReply {
    let transport = FakeTransport()
    transport.on("POST v1/chatbot", .json(status: status, body: body))
    return try await makeRepository(transport).send(messageId: "m", text: "t", context: "")
}

private let stats = #"[ { "name": "hp", "baseValue": 35 }, { "name": "special-attack", "baseValue": 50 } ]"#

@Suite("Chatbot repository (api.md §17)")
struct ChatbotRepositoryTests {
    @Test("reads the intro from the api.md sample")
    func intro() async throws {
        let transport = FakeTransport()
        transport.on(
            "GET v1/chatbot/intro",
            .json(
                status: 200,
                body: #"""
                    { "bubbles": [ { "type": "text", "text": "Chào bạn! Mình là trợ lý Pokémon." } ],
                      "suggestions": ["Pikachu hệ gì?", "So sánh Pikachu và Raichu", "Pokémon hệ lửa", "Pokémon ngẫu nhiên"],
                      "creditCost": 1, "creditBalance": 20 }
                    """#))
        let intro = try await makeRepository(transport).intro()
        #expect(intro.bubbles == [.text("Chào bạn! Mình là trợ lý Pokémon.")])
        #expect(intro.suggestions.count == 4)
        #expect(intro.creditCost == 1)
        #expect(intro.creditBalance == 20)
    }

    @Test("the api.md answer: text + evolution chain, context and balance")
    func evolution() async throws {
        let result = try await send(
            reply(
                bubbles: #"""
                    { "type": "text", "text": "Chuỗi tiến hóa của Pikachu:" },
                    { "type": "evolution_chain", "fallbackText": "Pichu → Pikachu → Raichu",
                      "chain": { "pokemon": \#(item(172, "pichu")), "condition": null, "evolvesTo": [
                        { "pokemon": \#(item(25, "pikachu")), "condition": { "trigger": "level-up", "minLevel": null, "item": null },
                          "evolvesTo": [] } ] } }
                    """#))
        #expect(result.context == "eyJwIjoyNX0")
        #expect(result.creditCost == 1)
        #expect(result.creditBalance == 19)
        #expect(result.suggestions == ["Chỉ số Pikachu"])
        #expect(result.actions.isEmpty)
        guard case .evolutionChain(let root, let fallback) = result.bubbles.last else {
            Issue.record("no chain")
            return
        }
        #expect(fallback == "Pichu → Pikachu → Raichu")
        #expect(root.pokemon.id == 172)
        #expect(root.condition == nil)
        #expect(root.evolvesTo.first?.condition?.trigger == .levelUp)
    }

    @Test("image, card, list, stats and compare bubbles (api.md §17.3)")
    func otherTypes() async throws {
        let side =
            #"{ "pokemon": \#(item(25, "pikachu")), "stats": \#(stats), "total": 85, "heightDecimeters": 4, "weightHectograms": 60 }"#
        let result = try await send(
            reply(
                bubbles: #"""
                    { "type": "image", "pokemonId": 25, "imageUrl": "https://example.com/25.png", "fallbackText": "Hình Pikachu" },
                    { "type": "pokemon_card", "pokemon": \#(item(25, "pikachu")), "fallbackText": "Pikachu" },
                    { "type": "pokemon_list", "items": [\#(item(4, "charmander")), \#(item(5, "charmeleon"))], "fallbackText": "Hệ lửa" },
                    { "type": "stats", "pokemon": \#(item(25, "pikachu")), "stats": \#(stats), "total": 85, "fallbackText": "Chỉ số" },
                    { "type": "compare", "left": \#(side), "right": \#(side), "fallbackText": "So sánh" }
                    """#))
        #expect(result.bubbles.map(\.spokenText) == ["Hình Pikachu", "Pikachu", "Hệ lửa", "Chỉ số", "So sánh"])
        guard result.bubbles.count == 5, case .image(let id, _, _) = result.bubbles[0],
            case .pokemonCard(let card, _) = result.bubbles[1], case .pokemonList(let list, _) = result.bubbles[2],
            case .stats(_, let values, let total, _) = result.bubbles[3],
            case .compare(let left, let right, _) = result.bubbles[4]
        else {
            Issue.record("wrong types: \(result.bubbles)")
            return
        }
        #expect(id == 25)
        #expect(card.types == [.electric])
        #expect(list.map(\.summary.id) == [4, 5])
        #expect(values.map(\.type) == [.hp, .specialAttack])
        #expect(total == 85)
        #expect(left == right)
        #expect(left.heightDecimeters == 4)
        #expect(left.weightHectograms == 60)
    }

    @Test("an unknown or broken bubble shows its fallback text and never loses the answer")
    func unknownAndMalformed() async throws {
        let result = try await send(
            reply(
                bubbles: #"""
                    { "type": "hologram", "fallbackText": "Loại mới" },
                    { "type": "pokemon_card", "pokemon": { "id": "x" }, "fallbackText": "Thẻ hỏng" },
                    { "type": "pokemon_list", "items": [], "fallbackText": "Danh sách rỗng" },
                    { "type": "stats" },
                    { "fallbackText": "Không có type" },
                    { "type": "hologram" },
                    7, null,
                    { "type": "text", "text": "Vẫn còn" }
                    """#))
        #expect(
            result.bubbles == [
                .unknown(fallback: "Loại mới"), .unknown(fallback: "Thẻ hỏng"), .unknown(fallback: "Danh sách rỗng"),
                .unknown(fallback: "Không có type"), .text("Vẫn còn"),
            ])
    }

    @Test("insufficient credit is a normal answer; unknown actions are ignored")
    func actions() async throws {
        let result = try await send(
            reply(
                bubbles: #"{ "type": "text", "text": "Bạn đã hết credit" }"#,
                actions: #"["open_quiz", "open_moon", "open_topup"]"#, cost: 0))
        #expect(result.actions == [.openQuiz, .openTopup])
        #expect(result.creditCost == 0)
    }

    @Test("the request carries messageId, text and context, with the Bearer token")
    func request() async throws {
        let transport = FakeTransport()
        transport.on("POST v1/chatbot", .json(status: 200, body: reply(bubbles: "")))
        _ = try await makeRepository(transport).send(
            messageId: "b7c1d9a2-54b7-4b7e-9a53-1f0f7a1d2c33", text: "Pikachu tiến hóa thành gì", context: "ctx")
        let request = try #require(transport.requests.first)
        let body = try #require(request.httpBody)
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: String])
        #expect(
            json == [
                "messageId": "b7c1d9a2-54b7-4b7e-9a53-1f0f7a1d2c33", "text": "Pikachu tiến hóa thành gì",
                "context": "ctx",
            ])
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer abc")
    }

    @Test("an HTTP error keeps its code")
    func httpError() async {
        await #expect(throws: AppError.server(status: 400, code: "invalid_body")) {
            _ = try await send(#"{"error":{"code":"invalid_body","message":"m","fields":{"text":"x"}}}"#, status: 400)
        }
    }
}
