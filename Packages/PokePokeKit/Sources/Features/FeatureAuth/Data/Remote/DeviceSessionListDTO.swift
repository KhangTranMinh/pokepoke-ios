import AuthDomain
import Foundation

struct DeviceSessionListDTO: Decodable, Sendable { let items: [DeviceSessionDTO] }

struct DeviceSessionDTO: Decodable, Sendable {
    let id: String; let deviceName: String; let createdAt: Date; let lastUsedAt: Date; let current: Bool
    var model: DeviceSession {
        DeviceSession(id: id, deviceName: deviceName, createdAt: createdAt, lastUsedAt: lastUsedAt, isCurrent: current)
    }
}
