import DesignSystem
import Localization
import PokemonDomain
import SwiftUI
import Types

struct AbilitiesSection: View {
    let abilities: [PokemonAbility]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle("details_section_abilities")
            ForEach(abilities, id: \.name) { ability in
                HStack {
                    Text(verbatim: PokemonFormat.displayName(ability.name))
                    if ability.isHidden {
                        TypeChip(L10n.string("details_hidden_ability"), background: .secondary, foreground: .white)
                    }
                }
            }
        }
    }
}
