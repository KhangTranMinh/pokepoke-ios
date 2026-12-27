import AuthDomain
import FavouriteDomain
import Foundation
import Navigation
import PokemonDomain
import SwiftUI
import Types

#Preview("Login signing in") { LoginPreviewSamples.signingIn }
#Preview("Login signing in dark") { LoginPreviewSamples.signingIn.preferredColorScheme(.dark) }

/// Preview không import TestSupport: các bản giả nhỏ, private, chỉ để dựng `LoginViewModel`.
private enum LoginPreviewSamples {
    static var signingIn: some View {
        let favourites = FavouritesStore(repository: PreviewFavouritesRepository())
        let session = SessionStore(auth: PreviewAuthRepository(), favourites: favourites)
        let router = Router(isLoggedIn: { false }, isOnboardingCompleted: { true })
        let viewModel = LoginViewModel(session: session, google: PreviewGoogleSignIn(), router: router)
        // Google không bao giờ trả lời → màn ở trạng thái đang đăng nhập.
        return LoginView(viewModel: viewModel).task { await viewModel.signInWithGoogle() }
    }
}

private struct PreviewGoogleSignIn: GoogleSignInProviding {
    func idToken() async -> GoogleIdTokenResult {
        try? await Task.sleep(for: .seconds(3600))
        return .cancelled
    }

    func handle(_ url: URL) -> Bool { false }
}

private nonisolated struct PreviewFavouritesRepository: FavouritesRepository {
    func cached() async throws(AppError) -> [FavouritePokemon] { [] }
    func fetch() async throws(AppError) -> [FavouritePokemon] { [] }
    func add(_ pokemon: PokemonSummary, addedAt: Date) async throws(AppError) {}
    func remove(pokemonId: Int) async throws(AppError) {}
    func clearCache() async {}
}

private nonisolated struct PreviewAuthRepository: AuthRepository {
    func storedSession() -> Session? { nil }
    func token() async -> String? { nil }
    func login(googleIdToken: String) async throws(AppError) -> Session { throw .unknown }
    func logout() async throws(AppError) {}
    func clearLocal() async {}
    func refreshAccount() async throws(AppError) -> Session { throw .unknown }
    func sessions() async throws(AppError) -> [DeviceSession] { [] }
    func revokeSession(id: String) async throws(AppError) {}
}
