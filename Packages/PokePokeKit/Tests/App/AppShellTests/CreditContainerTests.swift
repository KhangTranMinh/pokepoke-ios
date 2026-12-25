import Domain
import Navigation
import TestSupport
import Testing
import Types

@testable import AppShell

@Suite("Container credit (api.md §14)")
@MainActor struct ContainerCreditTests {
    @Test("flag off: Me has no credit row and nothing is requested")
    func flagOff() async throws {
        let credit = FakeCreditRepository(saved: ("u1", 35))
        let container = try makeContainer(onboarded: true, loggedIn: true, credit: credit)
        #expect(!container.profile.showsCredit)
        await container.profile.refreshCredit()
        #expect(credit.balanceCalls == 0)
    }

    @Test("logged out: no credit row even when the flag is on")
    func loggedOut() throws {
        let container = try makeContainer(
            onboarded: true, loggedIn: false, featureFlags: FakeFeatureFlagsRepository(cached: ["credit_balance": true]))
        #expect(!container.profile.showsCredit)
    }

    @Test("flag on: the row shows the balance and opens the history")
    func row() async throws {
        let credit = FakeCreditRepository()
        credit.enqueueBalance(.success(20))
        let container = try makeContainer(
            onboarded: true, loggedIn: true,
            featureFlags: FakeFeatureFlagsRepository(cached: ["credit_balance": true]), credit: credit)
        #expect(container.profile.showsCredit)
        await container.profile.refreshCredit()
        #expect(container.profile.creditBalance == 20)
        #expect(!container.profile.isCreditStale)
        container.router.selectedTab = .me
        container.profile.openCredit()
        #expect(container.router.mePath == [.creditHistory])
    }

    @Test("logout removes the saved balance and the history screen from every tab")
    func logout() async throws {
        let credit = FakeCreditRepository(saved: ("u1", 35))
        let container = try makeContainer(
            onboarded: true, loggedIn: true,
            featureFlags: FakeFeatureFlagsRepository(cached: ["credit_balance": true]), credit: credit)
        #expect(container.credit.balance == 35)
        container.router.show(.creditHistory, in: .me)
        container.router.selectedTab = .favourite
        await container.session.logout()
        #expect(container.credit.balance == nil)
        #expect(credit.saved == nil)
        #expect(container.router.mePath.isEmpty)
    }
}
