import DesignSystem
import Domain
import Localization
import SwiftUI

func typeNames(_ types: [PokemonType]) -> some View {
    // Xếp dọc khi không đủ ngang (chữ lớn, cột hẹp).
    ViewThatFits(in: .horizontal) {
        HStack(spacing: 4) { typeChips(types) }
        VStack(spacing: 4) { typeChips(types) }
    }
}

private func typeChips(_ types: [PokemonType]) -> some View {
    ForEach(types, id: \.self) { type in
        TypeChip(
            L10n.string("details_type_\(type.rawValue)"), background: PokeColor.primaryContainer,
            foreground: .primary)
    }
}
