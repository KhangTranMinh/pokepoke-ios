import DesignSystem
import PokemonDomain
import SwiftUI

/// Lưới card, không biết ViewModel → preview được.
struct PokemonGrid: View {
    let items: [PokemonSummary]
    let onSelect: (PokemonSummary) -> Void
    var onAppear: (PokemonSummary) -> Void = { _ in }
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LazyVGrid(columns: typeSize.isAccessibilitySize ? pokemonGridColumnsLargeText : pokemonGridColumns, spacing: 12) {
            ForEach(items, id: \.id) { item in
                Button {
                    onSelect(item)
                } label: {
                    PokemonCard(
                        title: PokemonFormat.displayName(item.name), overline: PokemonFormat.displayId(item.id),
                        imageURL: item.thumbnailURL)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("pokemon_card_\(item.id)")
                .onAppear { onAppear(item) }
            }
        }
        .padding()
    }
}
