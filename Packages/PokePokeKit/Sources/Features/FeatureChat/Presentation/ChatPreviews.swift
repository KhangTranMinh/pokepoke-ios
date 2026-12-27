import ChatDomain
import PokemonDomain
import SwiftUI
import Types

private enum ChatPreviewSamples {
    static func pokemon(_ id: Int, _ name: String) -> ChatPokemon {
        let base = "https://dev.pokepoke-khang.duckdns.org/images"
        return ChatPokemon(
            summary: PokemonSummary(
                id: id, name: name, imageURL: URL(string: "\(base)/artwork/\(id).png") ?? URL(fileURLWithPath: "/"),
                thumbnailURL: URL(string: "\(base)/thumb/\(id).png") ?? URL(fileURLWithPath: "/")),
            types: [.electric])
    }

    static func side(_ pokemon: ChatPokemon) -> ChatCompareSide {
        ChatCompareSide(
            pokemon: pokemon, stats: [PokemonStat(type: .hp, baseValue: 35), PokemonStat(type: .speed, baseValue: 90)],
            total: 125, heightDecimeters: 4, weightHectograms: 60)
    }

    static let messages: [ChatMessage] = [
        ChatMessage(id: 1, content: .assistant([.text("Chào bạn! Mình là trợ lý Pokémon.")], actions: [])),
        ChatMessage(id: 2, content: .user("So sánh Pikachu và Raichu")),
        ChatMessage(
            id: 3,
            content: .assistant(
                [
                    .text("So sánh Pikachu và Raichu:"),
                    .compare(side(pokemon(25, "pikachu")), side(pokemon(26, "raichu")), fallback: ""),
                ], actions: [])),
        ChatMessage(id: 4, content: .user("Pikachu hệ gì?")),
        ChatMessage(id: 5, content: .assistant([.text("Bạn đã hết credit")], actions: [.openQuiz])),
    ]
}

private struct ChatPreview: View {
    let state: ChatContent.State
    var body: some View {
        ChatContent(state: state, draft: .constant(""), actions: ChatContent.Actions())
            .background(Color(.systemGroupedBackground))
    }
}

#Preview("Chat") {
    ChatPreview(
        state: .init(
            messages: ChatPreviewSamples.messages, suggestions: ["Pikachu hệ gì?", "Pokémon ngẫu nhiên"],
            balance: 0, resendableRow: 5))
}
#Preview("Send failed, dark, large text") {
    ChatPreview(state: .init(messages: ChatPreviewSamples.messages, sendError: .noConnection))
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility3)
}
