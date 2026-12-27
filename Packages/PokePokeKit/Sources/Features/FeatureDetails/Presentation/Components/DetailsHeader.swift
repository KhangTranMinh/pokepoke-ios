import DesignSystem
import Localization
import PokemonDomain
import SwiftUI
import Types

struct DetailsHeader: View {
    let detail: PokemonDetail

    var body: some View {
        VStack(spacing: 8) {
            RemoteImage(url: detail.summary.imageURL, size: 220)
            Text(verbatim: PokemonFormat.displayId(detail.summary.id)).font(.subheadline).foregroundStyle(.secondary)
            Text(verbatim: PokemonFormat.displayName(detail.summary.name)).font(.title.bold())
            HStack {
                ForEach(detail.types, id: \.self) { type in
                    TypeChip(L10n.string("details_type_\(type.rawValue)"), background: type.color, foreground: type.chipTextColor)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(
            (detail.types.first ?? .unknown).color.opacity(0.2),
            in: UnevenRoundedRectangle(bottomLeadingRadius: 28, bottomTrailingRadius: 28))
    }
}
