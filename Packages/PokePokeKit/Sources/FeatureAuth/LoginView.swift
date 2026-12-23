import DesignSystem
import Localization
import SwiftUI

/// Nội dung sheet Login (RootView `.sheet(isPresented: $router.isLoginPresented)`).
public struct LoginView: View {
    @Bindable var viewModel: LoginViewModel

    public init(viewModel: LoginViewModel) { self.viewModel = viewModel }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Spacer()
                PokeballIcon(size: 72)
                Text(L10n.string("auth_title")).font(.title.bold()).multilineTextAlignment(.center)
                Text(L10n.string("auth_subtitle")).multilineTextAlignment(.center).foregroundStyle(.secondary)
                Spacer()
                Button {
                    Task { await viewModel.signInWithGoogle() }
                } label: {
                    if viewModel.isSigningIn {
                        ProgressView().frame(maxWidth: .infinity)
                    } else {
                        Text(L10n.string("auth_continue_with_google")).frame(maxWidth: .infinity)
                    }
                }
                .pokeProminentButton()
                .controlSize(.large)
                .disabled(viewModel.isSigningIn)
                .accessibilityIdentifier("auth_google")
            }
            .padding()
            .frame(maxWidth: 480)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        viewModel.close()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel(L10n.string("auth_close"))
                    .accessibilityIdentifier("auth_close")
                }
            }
        }
        .errorAlert($viewModel.error)
        .alert(L10n.string("auth_google_failed"), isPresented: $viewModel.googleFailed) {
            Button(L10n.string("designsystem_ok"), role: .cancel) {}
        }
    }
}
