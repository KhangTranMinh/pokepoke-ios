import Domain
import Foundation
import SharedState
import TestSupport
import Testing
import Types

private let storeURL = URL(string: "https://example.com/app")

@MainActor
private func makeStore(
    min: String = "0.0.0", latest: String? = nil, url: URL? = storeURL, current: String = "1.9.0"
) -> AppUpdateStore {
    let repository = FakeAppConfigRepository(AppUpdateInfo(minVersion: min, latestVersion: latest, updateURL: url))
    return AppUpdateStore(repository: repository, currentVersion: current)
}

@Suite("App version gate (api.md §12)")
@MainActor struct AppUpdateStoreTests {
    @Test("below the minimum blocks the app")
    func belowMinimum() async {
        let store = makeStore(min: "1.10.0", latest: "1.10.0")
        await store.check()
        #expect(store.status == .required)
        #expect(!store.showsBanner)
        #expect(store.updateURL == storeURL)
    }

    @Test("below the latest shows a banner that stays dismissed")
    func banner() async {
        let store = makeStore(min: "1.0.0", latest: "1.10.0")
        await store.check()
        #expect(store.showsBanner)
        #expect(!store.isUpdateRequired)
        store.dismissBanner()
        await store.check()
        #expect(!store.showsBanner)
    }

    @Test(
        "no gate and no banner when current enough or a version is invalid",
        arguments: [
            ("1.9.0", "1.9.0", "1.9.0"), ("1.0.0", nil, "1.9.0"), ("abc", "xyz", "1.9.0"), ("9.0.0", "9.0.0", "dev"),
        ] as [(String, String?, String)])
    func noGate(minimum: String, latest: String?, current: String) async {
        let store = makeStore(min: minimum, latest: latest, current: current)
        await store.check()
        #expect(store.status == .upToDate)
    }

    @Test("a failed app-config request leaves the app usable")
    func failure() async {
        let store = AppUpdateStore(repository: FakeAppConfigRepository(error: .noConnection), currentVersion: "1.0.0")
        await store.check()
        #expect(store.status == .upToDate)
        #expect(!store.showsBanner)
    }

    @Test("426 blocks the app and a later app-config does not lift it")
    func updateRequired() async {
        let store = makeStore(min: "0.0.0", latest: "2.0.0")
        store.requireUpdate(updateURL: nil)
        #expect(store.isUpdateRequired)
        #expect(store.updateURL == nil)
        await store.check()
        #expect(store.isUpdateRequired)
        #expect(store.updateURL == storeURL)  // lấy được URL từ app-config
    }
}
