import Core
import Domain
import Foundation
import Networking
import os
import Synchronization

/// Token hiện tại trong bộ nhớ (nạp từ Keychain khi tạo). HTTPClient đọc mỗi request.
public final class TokenStore: Sendable {
    private let value: Mutex<String?>
    public init(secure: any SecureStore) { value = Mutex((try? secure.string(AuthRepositoryImpl.Key.token)) ?? nil) }
    public var current: String? { value.withLock { $0 } }
    func set(_ token: String?) { value.withLock { $0 = token } }
}

/// Session trong Keychain (service "<bundleId>.auth", khóa plan.md §7). Token giữ thêm trong bộ nhớ.
public final class AuthRepositoryImpl: AuthRepository {
    enum Key {
        static let token = "token", expiresAt = "expires_at", userId = "user_id", email = "email"
        static let displayName = "display_name", loggedInAt = "logged_in_at"
    }

    private let client: HTTPClient
    private let secure: any SecureStore
    private let tokens: TokenStore
    private let now: @Sendable () -> Date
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
              let loggedIn = (try? secure.string(Key.loggedInAt))?.flatMap(Double.init) else { return nil }
        return Session(userId: userId, email: email, displayName: name, loggedInAt: Date(timeIntervalSince1970: loggedIn))
    }

    public func token() async -> String? { tokens.current }

    public func login(googleIdToken: String) async throws(AppError) -> Session {
        let body = try await appErrorOf { try JSONCoding.encoder.encode(GoogleLoginBody(idToken: googleIdToken)) }
        let result = try await client.send(HTTPRequest(.post, "v1/auth/google", body: body, sendsToken: false),
                                           as: LoginResultDTO.self)
        guard result.status == "authenticated", let token = result.session, let user = result.user else { throw .invalidData }
        let session = Session(userId: user.id, email: user.email, displayName: user.displayName, loggedInAt: now())
        do {
            // user_id ghi cuối: thiếu user_id = chưa đăng nhập (ghi dở không thành session hỏng).
            try secure.set(token.token, Key.token)
            try secure.set(String(token.expiresAt.timeIntervalSince1970), Key.expiresAt)
            try secure.set(user.email, Key.email)
            try secure.set(user.displayName, Key.displayName)
            try secure.set(String(session.loggedInAt.timeIntervalSince1970), Key.loggedInAt)
            try secure.set(user.id, Key.userId)
        } catch {
            throw .storage
        }
        tokens.set(token.token)
        return session
    }

    public func logout() async throws(AppError) {
        try await client.send(HTTPRequest(.post, "v1/auth/logout"))
    }

    public func clearLocal() async {
        tokens.set(nil)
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
