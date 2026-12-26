import Foundation
import Networking
import ServerRules
import UIKit

/// Giá trị phụ thuộc UIKit của heartbeat; test truyền giá trị cố định.
public struct DeviceEnvironment: Sendable {
    public let osVersion: String
    public let deviceModel: String
    public init(osVersion: String, deviceModel: String) { self.osVersion = osVersion; self.deviceModel = deviceModel }

    @MainActor public static var current: DeviceEnvironment {
        DeviceEnvironment(
            osVersion: UIDevice.current.systemVersion,
            deviceModel: ClientHeaders.deviceName(model: UIDevice.current.model))
    }
}
