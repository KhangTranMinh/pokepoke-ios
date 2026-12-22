import Domain
import Foundation

// JSON của backend (api.md §2–§6). Tên field y hệt JSON. Field không dùng bỏ qua.

struct UserDTO: Decodable, Sendable { let id: String; let email: String; let displayName: String }
struct SessionTokensDTO: Decodable, Sendable {
    let accessToken: String
    let accessTokenExpiresAt: Date
    let refreshToken: String
    let refreshTokenExpiresAt: Date
}
struct LoginResultDTO: Decodable, Sendable { let status: String; let session: SessionTokensDTO?; let user: UserDTO? }
struct RefreshResultDTO: Decodable, Sendable { let session: SessionTokensDTO }
struct RefreshTokenBody: Encodable, Sendable { let refreshToken: String }   // refresh và logout
struct DeviceSessionListDTO: Decodable, Sendable { let items: [DeviceSessionDTO] }
struct DeviceSessionDTO: Decodable, Sendable {
    let id: String; let deviceName: String; let createdAt: Date; let lastUsedAt: Date; let current: Bool
    var model: DeviceSession {
        DeviceSession(id: id, deviceName: deviceName, createdAt: createdAt, lastUsedAt: lastUsedAt, isCurrent: current)
    }
}
struct GoogleLoginBody: Encodable, Sendable { let idToken: String }
