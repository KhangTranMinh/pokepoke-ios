import DesignSystem
import Localization
import SwiftUI

/// Không biết ViewModel → preview được.
struct AppearanceContent: View {
    struct State {
        var name = ""
        var avatarImageURL: URL?
        var frame: AvatarFrame?
        var frames: [AppearanceChoice] = []
        var themes: [AppearanceChoice] = []
        var icons: [AppearanceChoice] = []
        var canOpenSubscription = true
        var isSaving = false
    }

    struct Actions {
        var pickAvatar: () -> Void = {}
        var selectFrame: (AppearanceChoice) -> Void = { _ in }
        var selectTheme: (AppearanceChoice) -> Void = { _ in }
        var selectIcon: (AppearanceChoice) -> Void = { _ in }
    }

    let state: State
    let actions: Actions

    var body: some View {
        List {
            Section {
                VStack(spacing: 8) {
                    AvatarView(initial: initial, imageURL: state.avatarImageURL, frame: state.frame, size: 96)
                    Text(verbatim: state.name).font(.headline)
                    if state.isSaving { ProgressView() }
                }
                .frame(maxWidth: .infinity)
                Button(action: actions.pickAvatar) {
                    Label(L10n.string("appearance_pick_avatar"), systemImage: "person.crop.circle")
                }
                .disabled(state.isSaving)
                .accessibilityIdentifier("appearance_pick_avatar")
            }
            Section(L10n.string("appearance_frames")) {
                ForEach(state.frames) { choice in
                    ChoiceRow(
                        title: frameTitle(choice.itemId), choice: choice,
                        canOpenSubscription: state.canOpenSubscription, isDisabled: state.isSaving,
                        action: { actions.selectFrame(choice) }
                    ) {
                        AvatarView(initial: initial, imageURL: nil, frame: AvatarFrame(id: choice.itemId), size: 36)
                    }
                    .accessibilityIdentifier("appearance_frame_\(choice.itemId ?? "none")")
                }
            }
            Section(L10n.string("appearance_themes")) {
                ForEach(state.themes) { choice in
                    ChoiceRow(
                        title: themeTitle(choice.itemId), choice: choice,
                        canOpenSubscription: state.canOpenSubscription, isDisabled: state.isSaving,
                        action: { actions.selectTheme(choice) }
                    ) {
                        Circle().fill(PokeTheme(id: choice.itemId).primary).frame(width: 28, height: 28)
                    }
                    .accessibilityIdentifier("appearance_theme_\(choice.itemId ?? "default")")
                }
            }
            if !state.icons.isEmpty {
                Section(L10n.string("appearance_icons")) {
                    ForEach(state.icons) { choice in
                        ChoiceRow(
                            title: themeTitle(choice.itemId), choice: choice,
                            canOpenSubscription: state.canOpenSubscription, isDisabled: state.isSaving,
                            action: { actions.selectIcon(choice) }
                        ) {
                            AppIconPreview(iconId: choice.itemId)
                        }
                        .accessibilityIdentifier("appearance_icon_\(choice.itemId ?? "default")")
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .frame(maxWidth: 700)
        .frame(maxWidth: .infinity)
    }

    private var initial: String { state.name.first.map { String($0).uppercased() } ?? "" }

    private func frameTitle(_ id: String?) -> String { L10n.string("appearance_frame_\(id ?? "none")") }

    /// Tên hệ dùng chung với màn Details.
    private func themeTitle(_ id: String?) -> String {
        id.map { L10n.string("details_type_\($0)") } ?? L10n.string("appearance_theme_default")
    }
}
