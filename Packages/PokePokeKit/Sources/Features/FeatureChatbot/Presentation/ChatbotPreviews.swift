import ChatbotDomain
import PokemonDomain
import SwiftUI
import Types

private enum ChatbotPreviewSamples {
    static func pokemon(_ id: Int, _ name: String) -> ChatbotPokemon {
        let base = "https://dev.pokepoke-khang.duckdns.org/images"
        return ChatbotPokemon(
            summary: PokemonSummary(
                id: id, name: name, imageURL: URL(string: "\(base)/artwork/\(id).png") ?? URL(fileURLWithPath: "/"),
                thumbnailURL: URL(string: "\(base)/thumb/\(id).png") ?? URL(fileURLWithPath: "/")),
            types: [.electric])
    }

    static func side(_ pokemon: ChatbotPokemon) -> ChatbotCompareSide {
        ChatbotCompareSide(
            pokemon: pokemon, stats: [PokemonStat(type: .hp, baseValue: 35), PokemonStat(type: .speed, baseValue: 90)],
            total: 125, heightDecimeters: 4, weightHectograms: 60)
    }

    static let messages: [ChatbotMessage] = [
        ChatbotMessage(id: 1, content: .assistant([.text("Chào bạn! Mình là trợ lý Pokémon.")], actions: [])),
        ChatbotMessage(id: 2, content: .user("So sánh Pikachu và Raichu")),
        ChatbotMessage(
            id: 3,
            content: .assistant(
                [
                    .text("So sánh Pikachu và Raichu:"),
                    .compare(side(pokemon(25, "pikachu")), side(pokemon(26, "raichu")), fallback: ""),
                ], actions: [])),
        ChatbotMessage(id: 4, content: .user("Pikachu hệ gì?")),
        ChatbotMessage(id: 5, content: .assistant([.text("Bạn đã hết credit")], actions: [.openQuiz])),
    ]
}

private struct ChatbotPreview: View {
    let state: ChatbotContent.State
    var body: some View {
        ChatbotContent(state: state, draft: .constant(""), actions: ChatbotContent.Actions())
            .background(Color(.systemGroupedBackground))
    }
}

#Preview("Chatbot") {
    ChatbotPreview(
        state: .init(
            messages: ChatbotPreviewSamples.messages, suggestions: ["Pikachu hệ gì?", "Pokémon ngẫu nhiên"],
            balance: 0, resendableRow: 5))
}
#Preview("Send failed, dark, large text") {
    ChatbotPreview(state: .init(messages: ChatbotPreviewSamples.messages, sendError: .noConnection))
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility3)
}
