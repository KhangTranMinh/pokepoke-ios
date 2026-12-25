import TestSupport
import Testing
import Types

@testable import SharedState

@Test("settings persist to the store")
@MainActor func settingsPersist() {
    let store = InMemoryKeyValueStore()
    let settings = AppSettings(store: store)
    #expect(!settings.onboardingCompleted)
    settings.onboardingCompleted = true
    #expect(store.string("onboarding.completed") == "true")
    #expect(AppSettings(store: store).onboardingCompleted)
}
