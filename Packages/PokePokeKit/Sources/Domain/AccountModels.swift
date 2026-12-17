import Foundation

/// Tài khoản đang đăng nhập trên máy này (không chứa token).
public struct Session: Equatable, Sendable {
    public let userId: String
    public let email: String
    public let displayName: String
    public let loggedInAt: Date
    public init(userId: String, email: String, displayName: String, loggedInAt: Date) {
        self.userId = userId; self.email = email; self.displayName = displayName; self.loggedInAt = loggedInAt
    }
}

/// Một thiết bị đang đăng nhập (GET v1/me/sessions).
public struct DeviceSession: Equatable, Sendable, Identifiable {
    public let id: String
    public let deviceName: String
    public let createdAt: Date
    public let lastUsedAt: Date
    public let isCurrent: Bool
    public init(id: String, deviceName: String, createdAt: Date, lastUsedAt: Date, isCurrent: Bool) {
        self.id = id; self.deviceName = deviceName; self.createdAt = createdAt; self.lastUsedAt = lastUsedAt
        self.isCurrent = isCurrent
    }
}

public struct FavouritePokemon: Equatable, Sendable {
    public let pokemon: PokemonSummary
    public let addedAt: Date
    public init(pokemon: PokemonSummary, addedAt: Date) { self.pokemon = pokemon; self.addedAt = addedAt }
}

/// Thông tin gửi heartbeat (api.md §11.1), AppShell đọc mỗi lần gửi.
public struct HeartbeatDeviceInfo: Equatable, Sendable {
    public let flavor: String          // ENV_NAME
    public let appVersion: String
    public let buildNumber: Int
    public let osVersion: String       // UIDevice.current.systemVersion
    public let deviceModel: String     // = X-Device-Name
    public let locale: String          // "en" | "vi"
    public let pushEnabled: Bool
    public init(flavor: String, appVersion: String, buildNumber: Int, osVersion: String, deviceModel: String,
                locale: String, pushEnabled: Bool) {
        self.flavor = flavor; self.appVersion = appVersion; self.buildNumber = buildNumber; self.osVersion = osVersion
        self.deviceModel = deviceModel; self.locale = locale; self.pushEnabled = pushEnabled
    }
}

public struct HeartbeatRecord: Equatable, Sendable {
    public let sentAt: Date
    public let signature: String
    public init(sentAt: Date, signature: String) { self.sentAt = sentAt; self.signature = signature }
}
