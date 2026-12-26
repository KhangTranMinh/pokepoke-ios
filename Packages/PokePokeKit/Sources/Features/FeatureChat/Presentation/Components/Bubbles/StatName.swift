import Domain
import Localization

func statName(_ type: StatType) -> String {
    L10n.string("details_stat_\(type.rawValue.replacing("-", with: "_"))")
}
