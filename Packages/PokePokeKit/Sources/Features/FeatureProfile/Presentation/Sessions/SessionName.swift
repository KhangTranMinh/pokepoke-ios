import AuthDomain
import Localization

func sessionName(_ device: DeviceSession) -> String {
    device.deviceName.isEmpty ? L10n.string("profile_sessions_unknown_device") : device.deviceName
}
