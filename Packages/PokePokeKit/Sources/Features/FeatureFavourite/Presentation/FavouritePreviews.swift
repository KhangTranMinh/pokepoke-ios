import Foundation
import PokemonDomain
import SwiftUI

private let previewItems = (1...4).map {
    PokemonSummary(
        id: $0, name: "pokemon-\($0)", imageURL: URL(fileURLWithPath: "/"),
        thumbnailURL: URL(string: "https://dev.pokepoke-khang.duckdns.org/images/thumb/\($0).png") ?? URL(fileURLWithPath: "/"))
}

#Preview("List") { FavouriteList(items: previewItems, isOffline: false, onSelect: { _ in }, onRemove: { _ in }) }

#Preview("List offline dark") {
    FavouriteList(items: previewItems, isOffline: true, onSelect: { _ in }, onRemove: { _ in }).preferredColorScheme(.dark)
}

#Preview("Logged out") { FavouriteLoggedOutView {} }
#Preview("Empty") { FavouriteEmptyView() }
