import Foundation
import TestSupport
import Testing

@testable import Core

@Test("any error maps to AppError")
func mapping() {
    #expect(AppError(URLError(.notConnectedToInternet)) == .noConnection)
    #expect(AppError(URLError(.timedOut)) == .noConnection)
    #expect(AppError(URLError(.cancelled)) == .cancelled)
    #expect(AppError(CancellationError()) == .cancelled)
    #expect(AppError(AppError.notFound) == .notFound)
    #expect(AppError(NSError(domain: "x", code: 1)) == .unknown)
    #expect(AppError.server(status: 401, code: nil).isUnauthorized)
}

@Test("appErrorOf turns a thrown error into AppError")
func appErrorOfMaps() async {
    await #expect(throws: AppError.noConnection) {
        try await appErrorOf { throw URLError(.notConnectedToInternet) }
    }
}

@Test("settings persist to the store")
@MainActor func settingsPersist() {
    let store = InMemoryKeyValueStore()
    let settings = AppSettings(store: store)
    #expect(!settings.onboardingCompleted)
    settings.onboardingCompleted = true
    #expect(store.string("onboarding.completed") == "true")
    #expect(AppSettings(store: store).onboardingCompleted)
}
