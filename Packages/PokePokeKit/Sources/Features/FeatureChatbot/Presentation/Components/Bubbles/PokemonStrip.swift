import ChatbotDomain
import SwiftUI

struct PokemonStrip: View {
    let items: [ChatbotPokemon]
    let showPokemon: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 8) {
                ForEach(items, id: \.summary.id) { item in
                    PokemonTile(pokemon: item, showPokemon: showPokemon)
                        .frame(width: typeSize.isAccessibilitySize ? 220 : 130)
                        .chatbotCard()
                }
            }
        }
    }
}
