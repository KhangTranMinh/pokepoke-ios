import AppearanceDomain
import DesignSystem
import FeatureMe
import Foundation
import Navigation
import PaymentDomain
import TestSupport
import Testing
import Types
import UIKit

@testable import AppShell
@testable import EmbeddedShared

private let themed = Appearance(
    selected: AppearanceSelection(themeId: "water"), effective: AppearanceSelection(themeId: "water"))
private let plain = Appearance(selected: AppearanceSelection(themeId: "water"), effective: AppearanceSelection())

@Suite("Appearance wiring (api.md §20)")
@MainActor struct AppearanceRefreshTests {
    private func flags(_ appearance: Bool) -> FakeFeatureFlagsRepository {
        FakeFeatureFlagsRepository(cached: ["appearance": appearance, "subscription": true])
    }

    @Test("Me row and avatar follow the flag and the sign-in", arguments: [true, false])
    func meRow(isOn: Bool) throws {
        let repository = FakeAppearanceRepository(saved: themed, userId: Fixtures.session().userId)
        let container = try makeContainer(
            onboarded: true, loggedIn: true, featureFlags: flags(isOn), appearance: repository)
        #expect(container.me.showsAppearance == isOn)
        #expect(container.appearance.themeId == (isOn ? "water" : nil))
        let signedOut = try makeContainer(onboarded: true, loggedIn: false, featureFlags: flags(isOn))
        #expect(!signedOut.me.showsAppearance)
        guard isOn else { return }
        container.router.selectedTab = .me
        container.me.openAppearance()
        #expect(container.router.mePath == [.appearance])
    }

    @Test("the rewards page is opened with the effective theme")
    func rewardsTheme() throws {
        let repository = FakeAppearanceRepository(saved: themed, userId: Fixtures.session().userId)
        let container = try makeContainer(
            onboarded: true, loggedIn: true, featureFlags: flags(true), appearance: repository)
        container.httpClient = try makeBackendClient(FakeTransport())
        var built: [PokeTheme] = []
        let screen = container.makeRewardsScreen(startPath: "rewards") { _, _, _, theme, _ in
            built.append(theme)
            return EmbeddedPage(controller: UIViewController(), close: {})
        }
        _ = try #require(screen).make()
        #expect(built == [PokeTheme(id: "water")])
    }

    @Test("signing out returns to the default and leaves the screen")
    func signOut() async throws {
        let repository = FakeAppearanceRepository(saved: themed, userId: Fixtures.session().userId)
        let container = try makeContainer(
            onboarded: true, loggedIn: true, featureFlags: flags(true), appearance: repository)
        container.router.selectedTab = .me
        container.router.push(.appearance)
        await container.session.logout()
        #expect(container.appearance.themeId == nil)
        #expect(repository.stored == nil)
        #expect(container.router.mePath.isEmpty)
    }

    @Test("reloading the subscription reads effective again, without a restart")
    func planEnded() async throws {
        let repository = FakeAppearanceRepository(saved: themed, userId: Fixtures.session().userId)
        repository.enqueue(.success(plain))
        let payment = FakePaymentRepository()
        payment.enqueueCatalog(.success(PaymentCatalog(creditPacks: [])))
        payment.enqueueSubscription(.success(nil))
        let container = try makeContainer(
            onboarded: true, loggedIn: true, featureFlags: flags(true), payments: payment, appearance: repository)
        #expect(container.appearance.themeId == "water")
        await container.makeSubscriptionViewModel().load()
        #expect(container.appearance.themeId == nil)
    }

    @Test("a finished plan payment reads effective again")
    func planBought() async throws {
        let repository = FakeAppearanceRepository()
        repository.enqueue(.success(themed))
        let payment = FakePaymentRepository()
        payment.enqueueCheckout(
            .success(
                PaymentCheckout(
                    payment: Payment(id: "p1", productId: "monthly", amountVnd: 99000, status: .succeeded),
                    url: URL(fileURLWithPath: "/pay/x"))))
        let container = try makeContainer(
            onboarded: true, loggedIn: true, featureFlags: flags(true), payments: payment, appearance: repository)
        await container.payments.purchase(productId: "monthly")
        for _ in 0..<2000 where container.appearance.themeId == nil { try? await Task.sleep(for: .milliseconds(1)) }
        #expect(container.appearance.themeId == "water")
    }
}
