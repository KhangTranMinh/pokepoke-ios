import ChatbotDomain
import DesignSystem
import PokemonDomain
import SwiftUI

/// Ảnh + tên + hệ, bấm mở Details.
struct PokemonTile: View {
    let pokemon: ChatbotPokemon
    var imageSize: CGFloat = 88
    let showPokemon: (Int) -> Void

    var body: some View {
        Button {
            showPokemon(pokemon.summary.id)
        } label: {
            VStack(spacing: 4) {
                RemoteImage(url: pokemon.summary.thumbnailURL, size: imageSize)
                Text(verbatim: PokemonFormat.displayName(pokemon.summary.name))
                    .font(.headline)
                    .multilineTextAlignment(.center)
                typeNames(pokemon.types)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("chatbot_pokemon_\(pokemon.summary.id)")
    }
}
