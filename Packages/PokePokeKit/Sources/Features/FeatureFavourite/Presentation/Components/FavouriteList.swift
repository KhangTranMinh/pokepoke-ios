import DesignSystem
import Localization
import PokemonDomain
import SwiftUI

struct FavouriteList: View {
    let items: [PokemonSummary]
    let isOffline: Bool
    let onSelect: (PokemonSummary) -> Void
    let onRemove: (PokemonSummary) -> Void

    var body: some View {
        List {
            if isOffline {
                OfflineBanner().listRowSeparator(.hidden).listRowBackground(Color.clear)
            }
            ForEach(items, id: \.id) { item in
                Button {
                    onSelect(item)
                } label: {
                    HStack(spacing: 12) {
                        RemoteImage(url: item.thumbnailURL, size: 56)
                        VStack(alignment: .leading) {
                            Text(verbatim: PokemonFormat.displayName(item.name)).font(.headline)
                            Text(verbatim: PokemonFormat.displayId(item.id)).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("favourite_row_\(item.id)")
                .swipeActions {
                    Button(role: .destructive) {
                        onRemove(item)
                    } label: {
                        Label(L10n.string("favourite_remove"), systemImage: "trash")
                    }
                }
                .contextMenu {
                    Button(role: .destructive) {
                        onRemove(item)
                    } label: {
                        Label(L10n.string("favourite_remove"), systemImage: "trash")
                    }
                }
            }
        }
    }
}
