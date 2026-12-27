import CreditDomain
import FlagDomain
import TestSupport
import Testing

@testable import FeatureCredit

@Suite("Credit page (api.md §14)")
@MainActor struct CreditViewModelTests {
    let repository = FakeCreditRepository()

    private func makeViewModel(creditFlag: Bool) -> CreditViewModel {
        CreditViewModel(
            credit: CreditStore(repository: repository, userId: { "u1" }),
            featureFlags: FeatureFlagsStore(
                repository: FakeFeatureFlagsRepository(cached: ["credit_balance": creditFlag, "topup": true])))
    }

    @Test("opening loads the balance only; the history belongs to its own page")
    func start() async {
        repository.enqueueBalance(.success(20))
        let viewModel = makeViewModel(creditFlag: true)
        await viewModel.start()
        #expect(viewModel.balance == 20)
        #expect(repository.cursors.isEmpty)
    }

    @Test("credit_balance off: nothing is shown and nothing is requested")
    func flagOff() async {
        let viewModel = makeViewModel(creditFlag: false)
        await viewModel.start()
        #expect(!viewModel.showsBalance)
        #expect(repository.balanceCalls == 0)
    }
}
