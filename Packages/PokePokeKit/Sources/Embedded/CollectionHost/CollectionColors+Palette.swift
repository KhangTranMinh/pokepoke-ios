import EmbeddedShared
import PokePokeCollection

extension CollectionColors {
    @MainActor
    init(_ p: EmbeddedPalette) {
        self.init(
            background: p.background, surface: p.surface, inset: p.inset, text: p.text, muted: p.muted,
            outline: p.outline, accent: p.accent, onAccent: p.onAccent, container: p.container,
            onContainer: p.onContainer, gold: p.gold, error: p.error)
    }
}
