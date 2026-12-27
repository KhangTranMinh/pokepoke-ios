import DesignSystem
import Localization
import SwiftUI

let previewFrameChoices = [
    AppearanceChoice(itemId: nil, isCurrent: false, isWaiting: false, lockedPlan: nil),
    AppearanceChoice(itemId: "basic", isCurrent: true, isWaiting: false, lockedPlan: nil),
    AppearanceChoice(itemId: "gold", isCurrent: false, isWaiting: true, lockedPlan: "yearly"),
]

let previewThemeChoices =
    [AppearanceChoice(itemId: nil, isCurrent: false, isWaiting: false, lockedPlan: nil)]
    + ["fire", "water", "grass"].map {
        AppearanceChoice(itemId: $0, isCurrent: $0 == "water", isWaiting: false, lockedPlan: nil)
    }
    + ["electric", "psychic", "dragon"].map {
        AppearanceChoice(itemId: $0, isCurrent: false, isWaiting: false, lockedPlan: "yearly")
    }

let previewIconChoices =
    [AppearanceChoice(itemId: nil, isCurrent: true, isWaiting: false, lockedPlan: nil)]
    + ["fire", "water"].map { AppearanceChoice(itemId: $0, isCurrent: false, isWaiting: false, lockedPlan: nil) }
    + ["electric", "dragon"].map {
        AppearanceChoice(itemId: $0, isCurrent: false, isWaiting: false, lockedPlan: "yearly")
    }

private func screen(theme: PokeTheme) -> some View {
    NavigationStack {
        AppearanceContent(
            state: .init(
                name: "Ash", frame: .basic, frames: previewFrameChoices, themes: previewThemeChoices,
                icons: previewIconChoices),
            actions: .init()
        )
        .navigationTitle(L10n.string("appearance_title"))
    }
    .environment(\.pokeTheme, theme)
    .tint(theme.primary)
}

#Preview("Appearance") { screen(theme: .init(kind: .water)) }
#Preview("Appearance dark large text") {
    screen(theme: .standard).preferredColorScheme(.dark).dynamicTypeSize(.accessibility3)
}
