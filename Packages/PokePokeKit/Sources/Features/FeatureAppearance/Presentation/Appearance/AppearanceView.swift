import DesignSystem
import Localization
import SwiftUI

public struct AppearanceView: View {
    @State private var viewModel: AppearanceViewModel
    @State private var isPickingAvatar = false

    public init(viewModel: AppearanceViewModel) { _viewModel = State(initialValue: viewModel) }

    public var body: some View {
        content
            .navigationTitle(L10n.string("appearance_title"))
            .task { await viewModel.load() }
            .errorAlert($viewModel.error)
            .alert(
                viewModel.requiredPlan.map(requiredPlanText) ?? "",
                isPresented: Binding(
                    get: { viewModel.requiredPlan != nil }, set: { if !$0 { viewModel.requiredPlan = nil } })
            ) {
                if viewModel.canOpenSubscription {
                    Button(L10n.string("appearance_see_plans")) { viewModel.openSubscription() }
                }
                Button(L10n.string("designsystem_ok"), role: .cancel) {}
            } message: {
                Text(L10n.string("appearance_plan_required_message"))
            }
            .sheet(isPresented: $isPickingAvatar) {
                AvatarPickerView(viewModel: viewModel.makeAvatarPickerViewModel()) { pokemonId in
                    isPickingAvatar = false
                    Task { await viewModel.selectAvatar(pokemonId) }
                } cancel: {
                    isPickingAvatar = false
                }
            }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.phase {
        case .loading:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let error):
            ErrorView(error: error) { Task { await viewModel.load() } }
        case .loaded:
            AppearanceContent(
                state: .init(
                    name: viewModel.name, avatarImageURL: viewModel.avatarImageURL, frame: viewModel.frame,
                    frames: viewModel.frameChoices, themes: viewModel.themeChoices, icons: viewModel.iconChoices,
                    canOpenSubscription: viewModel.canOpenSubscription, isSaving: viewModel.isSaving),
                actions: .init(
                    pickAvatar: { isPickingAvatar = true },
                    selectFrame: { choice in Task { await viewModel.selectFrame(choice) } },
                    selectTheme: { choice in Task { await viewModel.selectTheme(choice) } },
                    selectIcon: { choice in Task { await viewModel.selectIcon(choice) } })
            )
            .refreshable { await viewModel.load() }
        }
    }
}
