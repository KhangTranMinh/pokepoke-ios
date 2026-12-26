import AuthDomain
import Foundation
import Types

// Fake repository cho test ViewModel / store. MainActor: test (@MainActor) đặt kết quả rồi gọi, không cần await.
// Method async của class MainActor thỏa được requirement async của protocol Sendable.

@MainActor
public final class FakeAuthRepository: AuthRepository {
    public nonisolated let initialSession: Session?
    public var currentToken: String?
    public var loginResult: Result<Session, AppError> = .failure(.unknown)
    public var sessionsResult: Result<[DeviceSession], AppError> = .success([])
    public var accountResult: Result<Session, AppError> = .failure(.unknown)
    public var revokeResult: Result<Void, AppError> = .success(())
    public private(set) var revokedIds: [String] = []
    public private(set) var logoutCount = 0
    public private(set) var clearCount = 0

    public nonisolated init(session: Session? = nil, token: String? = nil) {
        initialSession = session
        currentToken = token
    }

    public nonisolated func storedSession() -> Session? { initialSession }
    public func token() async -> String? { currentToken }

    public func login(googleIdToken: String) async throws(AppError) -> Session {
        let session = try loginResult.get()
        currentToken = "token-\(googleIdToken)"
        return session
    }

    public func logout() async throws(AppError) { logoutCount += 1 }
    public func clearLocal() async { clearCount += 1; currentToken = nil }
    public func refreshAccount() async throws(AppError) -> Session { try accountResult.get() }
    public func sessions() async throws(AppError) -> [DeviceSession] { try sessionsResult.get() }
    public func revokeSession(id: String) async throws(AppError) {
        revokedIds.append(id)
        try revokeResult.get()
    }
}
