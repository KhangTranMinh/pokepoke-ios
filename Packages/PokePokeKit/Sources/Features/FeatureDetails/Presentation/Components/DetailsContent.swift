import DesignSystem
import PokemonDomain
import SwiftUI

/// Nội dung đã tải xong, không biết ViewModel → preview được.
struct DetailsContent: View {
    let detail: PokemonDetail
    let isOffline: Bool
    let onSelectEvolution: (Int) -> Void
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ScrollView {
            if isOffline { OfflineBanner().padding(.horizontal) }
            DetailsHeader(detail: detail)
            Group {
                if sizeClass == .regular {
                    Grid(alignment: .topLeading, horizontalSpacing: 24, verticalSpacing: 24) {
                        GridRow {
                            VStack(alignment: .leading, spacing: 24) {
                                AboutSection(detail: detail)
                                AbilitiesSection(abilities: detail.abilities)
                            }
                            StatsSection(stats: detail.stats)
                        }
                        GridRow { EvolutionSection(detail: detail, onSelect: onSelectEvolution).gridCellColumns(2) }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 24) {
                        AboutSection(detail: detail)
                        AbilitiesSection(abilities: detail.abilities)
                        StatsSection(stats: detail.stats)
                        EvolutionSection(detail: detail, onSelect: onSelectEvolution)
                    }
                }
            }
            .padding()
            .frame(maxWidth: 800)
        }
    }
}
