import DesignSystem
import Localization
import PokemonDomain
import SwiftUI
import Types

struct StatsSection: View {
    let stats: [PokemonStat]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle("details_section_stats")
            ForEach(stats, id: \.type) { stat in
                let name = L10n.string("details_stat_\(stat.type.rawValue.replacing("-", with: "_"))")
                let bar = ProgressView(value: min(Double(stat.baseValue), 255), total: 255)
                if typeSize.isAccessibilitySize {
                    // Cột rộng cố định không đủ cho chữ cỡ accessibility → tên + số một hàng, thanh bên dưới.
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(name).font(.subheadline)
                            Spacer()
                            Text(verbatim: String(stat.baseValue)).font(.subheadline.monospacedDigit())
                        }
                        bar
                    }
                } else {
                    HStack {
                        Text(name).font(.subheadline).frame(width: 110, alignment: .leading)
                        Text(verbatim: String(stat.baseValue)).font(.subheadline.monospacedDigit()).frame(width: 36, alignment: .trailing)
                        bar
                    }
                }
            }
        }
    }
}
