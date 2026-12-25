import Foundation

struct HeartbeatBody: Encodable {
    let installationId: String
    let platform = "ios"
    let flavor: String
    let appVersion: String
    let buildNumber: Int
    let osVersion: String
    let deviceModel: String
    let locale: String
    let pushEnabled: Bool
}
