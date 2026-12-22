import Core
import Domain
import Foundation
import Networking
import os
import Synchronization

/// Cặp token hiện tại trong bộ nhớ (nạp từ Keychain khi tạo). HTTPClient đọc access token mỗi request.
public final class TokenStore: Sendable {
    private let value: Mutex<(access: String, refresh: String)?>
    public init(secure: any SecureStore) {
        let access = (try? secure.string(AuthRepositoryImpl.Key.accessToken)) ?? nil
        let refresh = (try? secure.string(AuthRepositoryImpl.Key.refreshToken)) ?? nil
        if let access, let refresh { value = Mutex((access, refresh)) } else { value = Mutex(nil) }
    }
    public var current: String? { value.withLock { $0?.access } }
    var refreshToken: String? { value.withLock { $0?.refresh } }
    func set(access: String, refresh: String) { value.withLock { $0 = (access, refresh) } }
    func clear() { value.withLock { $0 = nil } }
}

/// Session trong Keychain (service "<bundleId>.auth", khóa plan.md §7). Token giữ thêm trong bộ nhớ.
public final class AuthRepositoryImpl: AuthRepository {
    enum Key {
        static let accessToken = "access_token", accessTokenExpiresAt = "access_token_expires_at"
        static let refreshToken = "refresh_token", refreshTokenExpiresAt = "refresh_token_expires_at"
        static let userId = "user_id", email = "email"
        static let displayName = "display_name", loggedInAt = "logged_in_at"
    }

    private let client: HTTPClient
    private let secure: any SecureStore
    private let tokens: TokenStore
    private let now: @Sendable () -> Date
    private let refresher = TokenRefresher()
    private let log = Logger(subsystem: "pokepoke", category: "AuthRepository")

    /// `tokens` dùng chung với closure `token` của HTTPClient (AppContainer tạo TokenStore trước cả hai).
    public init(client: HTTPClient, secure: any SecureStore, tokens: TokenStore,
                now: @escaping @Sendable () -> Date = Date.init) {
        self.client = client
        self.secure = secure
        self.tokens = tokens
        self.now = now
    }

    public func storedSession() -> Session? {
        guard let userId = try? secure.string(Key.userId), let email = try? secure.string(Key.email),
              let name = try? secure.string(Key.displayName),
              (try? secure.string(Key.refreshToken)) != nil,
              let loggedIn = (try? secure.string(Key.loggedInAt))?.flatMap(Double.init) else { return nil }
        return Session(userId: userId, email: email, displayName: name, loggedInAt: Date(timeIntervalSince1970: loggedIn))
    }

    public func token() async -> String? { tokens.current }

    public func login(googleIdToken: String) async throws(AppError) -> Session {
        let body = try await appErrorOf { try JSONCoding.encoder.encode(GoogleLoginBody(idToken: googleIdToken)) }
        let result = try await client.send(HTTPRequest(.post, "v1/auth/google", body: body, sendsToken: false),
                                           as: LoginResultDTO.self)
        guard result.status == "authenticated", let tokens = result.session, let user = result.user else { throw .invalidData }
        let session = Session(userId: user.id, email: user.email, displayName: user.displayName, loggedInAt: now())
        do {
            // user_id ghi cuối: thiếu user_id = chưa đăng nhập (ghi dở không thành session hỏng).
            try writeTokens(tokens)
            try secure.set(user.email, Key.email)
            try secure.set(user.displayName, Key.displayName)
            try secure.set(String(session.loggedInAt.timeIntervalSince1970), Key.loggedInAt)
            try secure.set(user.id, Key.userId)
        } catch {
            throw .storage
        }
        self.tokens.set(access: tokens.accessToken, refresh: tokens.refreshToken)
        return session
    }

    private func writeTokens(_ tokens: SessionTokensDTO) throws {
        try secure.set(tokens.accessToken, Key.accessToken)
        try secure.set(String(tokens.accessTokenExpiresAt.timeIntervalSince1970), Key.accessTokenExpiresAt)
        try secure.set(tokens.refreshToken, Key.refreshToken)
        try secure.set(String(tokens.refreshTokenExpiresAt.timeIntervalSince1970), Key.refreshTokenExpiresAt)
    }

    /// Không nằm trong protocol Domain (Domain không biết Networking); AppShell nối vào `HTTPClient.refresh`.
    public func refreshTokens(expired expiredAccessToken: String) async -> TokenRefreshResult {
        if let current = tokens.current, current != expiredAccessToken { return .refreshed(accessToken: current) }
        guard tokens.refreshToken != nil else { return .loggedOut }
        return await refresher.run { [self] in await performRefresh() }
    }

    private func performRefresh() async -> TokenRefreshResult {
        guard let refreshToken = tokens.refreshToken else { return .loggedOut }
        do throws(AppError) {
            let body = try await appErrorOf { try JSONCoding.encoder.encode(RefreshTokenBody(refreshToken: refreshToken)) }
            let result = try await client.send(HTTPRequest(.post, "v1/auth/refresh", body: body, sendsToken: false),
                                               as: RefreshResultDTO.self)
            do { try writeTokens(result.session) } catch { return .failed(.storage) }
            tokens.set(access: result.session.accessToken, refresh: result.session.refreshToken)
            return .refreshed(accessToken: result.session.accessToken)
        } catch {
            if case .server(status: 401, _) = error { return .loggedOut }
            return .failed(error)
        }
    }

    public func logout() async throws(AppError) {
        guard let refreshToken = tokens.refreshToken else { return }
        let body = try await appErrorOf { try JSONCoding.encoder.encode(RefreshTokenBody(refreshToken: refreshToken)) }
        try await client.send(HTTPRequest(.post, "v1/auth/logout", body: body, sendsToken: false))
    }

    public func clearLocal() async {
        tokens.clear()
        do { try secure.removeAll() } catch { log.error("Keychain removeAll: \(error)") }
    }

    public func refreshAccount() async throws(AppError) -> Session {
        let user = try await client.send(HTTPRequest(.get, "v1/me"), as: UserDTO.self)
        guard let current = storedSession(), current.userId == user.id else { throw .notFound }
        do {
            try secure.set(user.email, Key.email)
            try secure.set(user.displayName, Key.displayName)
        } catch {
            throw .storage
        }
        return Session(userId: user.id, email: user.email, displayName: user.displayName, loggedInAt: current.loggedInAt)
    }

    public func sessions() async throws(AppError) -> [DeviceSession] {
        try await client.send(HTTPRequest(.get, "v1/me/sessions"), as: DeviceSessionListDTO.self).items.map(\.model)
    }

    public func revokeSession(id: String) async throws(AppError) {
        try await client.send(HTTPRequest(.delete, "v1/me/sessions/\(id)"))
    }
}
