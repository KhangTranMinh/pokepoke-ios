import AppearanceDomain
import Foundation

struct AppearanceDTO: Decodable {
    struct Selection: Decodable {
        let avatarPokemonId: Int?
        let frameId: String?
        let themeId: String?
        let iconId: String?

        var model: AppearanceSelection {
            AppearanceSelection(avatarPokemonId: avatarPokemonId, frameId: frameId, themeId: themeId, iconId: iconId)
        }
    }
    struct Option: Decodable {
        let id: String
        let requiredPlan: String

        var model: AppearanceOption { AppearanceOption(id: id, requiredPlan: requiredPlan) }
    }
    struct Options: Decodable {
        let frames: [Option]
        let themes: [Option]
        let icons: [Option]
    }

    let selected: Selection
    let effective: Selection
    let avatarImageUrl: String?
    let options: Options

    var model: Appearance {
        Appearance(
            selected: selected.model, effective: effective.model,
            avatarImageURL: avatarImageUrl.flatMap(URL.init(string:)), frames: options.frames.map(\.model),
            themes: options.themes.map(\.model), icons: options.icons.map(\.model))
    }
}
