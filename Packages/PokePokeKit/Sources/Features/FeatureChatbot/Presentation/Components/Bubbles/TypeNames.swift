import DesignSystem
import Localization
import PokemonDomain
import SwiftUI

func typeNames(_ types: [PokemonType]) -> some View {
    // Xếp dọc khi không đủ ngang (chữ lớn, cột hẹp).
    ViewThatFits(in: .horizontal) {
        HStack(spacing: 4) { TypeChips(types: types) }
        VStack(spacing: 4) { TypeChips(types: types) }
    }
}

private struct TypeChips: View {
    let types: [PokemonType]
    @Environment(\.pokeTheme) private var theme

    var body: some View {
        ForEach(types, id: \.self) { type in
            TypeChip(
                L10n.string("details_type_\(type.rawValue)"), background: theme.primaryContainer,
                foreground: .primary)
        }
    }
}
