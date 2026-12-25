import Foundation
import Observation
import Storage

/// Cài đặt cục bộ nhỏ (UserDefaults), quan sát được từ SwiftUI. Khóa: plan.md §7.
/// Test: `AppSettings(store: InMemoryKeyValueStore())` (TestSupport).
@MainActor @Observable
public final class AppSettings {
    @ObservationIgnored private let store: any KeyValueStore

    public var onboardingCompleted: Bool {
        didSet { store.set(onboardingCompleted ? "true" : nil, Keys.onboardingCompleted) }
    }
    public var notificationPermissionAsked: Bool {
        didSet { store.set(notificationPermissionAsked ? "true" : nil, Keys.notificationPermissionAsked) }
    }

    public init(store: any KeyValueStore) {
        self.store = store
        onboardingCompleted = store.string(Keys.onboardingCompleted) == "true"
        notificationPermissionAsked = store.string(Keys.notificationPermissionAsked) == "true"
    }

    public enum Keys {
        public static let onboardingCompleted = "onboarding.completed"
        public static let notificationPermissionAsked = "notification.permission_asked"
        public static let installed = "app.installed"
    }
}
