import Foundation
import PokemonDomain
import SwiftUI

#Preview("Grid") {
    PokemonGrid(
        items: (1...6).map {
            PokemonSummary(
                id: $0, name: "pokemon-\($0)",
                imageURL: URL(fileURLWithPath: "/"),
                thumbnailURL: URL(string: "https://dev.pokepoke-khang.duckdns.org/images/thumb/\($0).png") ?? URL(fileURLWithPath: "/"))
        }, onSelect: { _ in })
}
