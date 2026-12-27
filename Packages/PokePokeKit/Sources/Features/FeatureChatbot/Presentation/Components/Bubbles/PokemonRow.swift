import ChatbotDomain
import DesignSystem
import PokemonDomain
import SwiftUI

/// Thẻ một Pokémon: ảnh bên trái, tên và hệ bên phải; chữ cỡ accessibility thì xếp dọc.
struct PokemonRow: View {
    let pokemon: ChatbotPokemon
    let showPokemon: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button {
            showPokemon(pokemon.summary.id)
        } label: {
            let layout =
                typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
            layout {
                RemoteImage(url: pokemon.summary.thumbnailURL, size: 72)
                VStack(alignment: typeSize.isAccessibilitySize ? .center : .leading, spacing: 4) {
                    Text(verbatim: PokemonFormat.displayName(pokemon.summary.name)).font(.headline)
                    typeNames(pokemon.types)
                }
                // Xếp dọc thì mũi tên đứng lẻ, bỏ.
                if !typeSize.isAccessibilitySize {
                    Image(systemName: "chevron.right").foregroundStyle(.secondary).accessibilityHidden(true)
                }
            }
            .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : nil)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("chatbot_pokemon_\(pokemon.summary.id)")
    }
}
