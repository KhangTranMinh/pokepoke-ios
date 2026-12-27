import DesignSystem
import Localization
import PokemonDomain
import SwiftUI
import Types

struct AboutSection: View {
    let detail: PokemonDetail

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle("details_section_about")
            HStack {
                fact("details_height", heightText(decimeters: detail.heightDecimeters))
                fact("details_weight", weightText(hectograms: detail.weightHectograms))
                fact("details_base_exp", detail.baseExperience.map { String($0) } ?? L10n.string("details_value_none"))
            }
        }
    }

    private func fact(_ labelKey: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: value).font(.headline)
            Text(L10n.string(labelKey)).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

func heightText(decimeters: Int) -> String { L10n.string("details_height_value", Double(decimeters) / 10) }
func weightText(hectograms: Int) -> String { L10n.string("details_weight_value", Double(hectograms) / 10) }
