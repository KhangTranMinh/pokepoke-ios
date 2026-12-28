import ChatbotDomain
import DesignSystem
import Localization
import SwiftUI

struct ChatbotBubbleView: View {
    let bubble: ChatbotBubble
    /// nil = hiện hết.
    var visible: Int?
    let showPokemon: (Int) -> Void

    var body: some View {
        switch bubble {
        case .text(let text), .unknown(let text):
            textBubble(text)
        case .image(let id, let url, let fallback):
            Button {
                showPokemon(id)
            } label: {
                RemoteImage(url: url, size: 220).chatbotCard()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(fallback)
            .accessibilityIdentifier("chatbot_image_\(id)")
        case .pokemonCard(let pokemon, _):
            PokemonRow(pokemon: pokemon, showPokemon: showPokemon).chatbotCard()
        case .pokemonList(let items, _):
            PokemonStrip(items: items, showPokemon: showPokemon)
        case .stats(let pokemon, let stats, let total, _):
            StatsBubble(pokemon: pokemon, stats: stats, total: total, showPokemon: showPokemon)
        case .evolutionChain(let root, _):
            ScrollView(.horizontal, showsIndicators: false) {
                EvolutionTree(stage: root, showPokemon: showPokemon).padding(12)
            }
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
        case .compare(let left, let right, _):
            CompareBubble(left: left, right: right, showPokemon: showPokemon)
        }
    }

    /// Phần chưa "gõ" tới vẫn chiếm chỗ (trong suốt) để bubble không nhảy kích thước.
    private func textBubble(_ text: String) -> some View {
        var styled = AttributedString(text)
        if let visible, visible < text.count {
            let start = styled.characters.index(styled.startIndex, offsetBy: visible)
            styled[start...].foregroundColor = .clear
        }
        return Text(styled)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
            .accessibilityLabel(L10n.string("chatbot_assistant", text))
    }
}
