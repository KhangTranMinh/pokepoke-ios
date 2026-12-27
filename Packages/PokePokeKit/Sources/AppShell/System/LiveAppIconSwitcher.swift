import AppearanceDomain
import UIKit
import os

/// Icon phụ tên `<icon chính>-<Id>` (`AppIcon-Dev-Fire`…), khai ở `configs/*.xcconfig`.
struct LiveAppIconSwitcher: AppIconSwitcher {
    var isSupported: Bool { UIApplication.shared.supportsAlternateIcons }

    var currentIconId: String? {
        guard let name = UIApplication.shared.alternateIconName else { return nil }
        return AppIcon.allCases.first { Self.name(of: $0, primary: primary) == name }?.rawValue ?? name
    }

    func setIcon(_ icon: AppIcon?) async -> Bool {
        do {
            try await UIApplication.shared.setAlternateIconName(icon.map { Self.name(of: $0, primary: primary) })
            return true
        } catch {
            Logger(subsystem: "pokepoke", category: "AppIcon").error("đổi icon lỗi: \(error.localizedDescription)")
            return false
        }
    }

    static func name(of icon: AppIcon, primary: String) -> String { "\(primary)-\(icon.rawValue.capitalized)" }

    /// Tên icon chính của bản này (actool ghi vào Info.plist).
    private var primary: String {
        let icons = Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any]
        let main = icons?["CFBundlePrimaryIcon"] as? [String: Any]
        return main?["CFBundleIconName"] as? String ?? "AppIcon"
    }
}
