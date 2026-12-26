import AuthDomain
import FavouriteDomain
import Foundation
import TestSupport
import Testing
import Types

@testable import FeatureProfile

@MainActor
struct SessionsViewModelTests {
    let auth = FakeAuthRepository(session: Fixtures.session())
    let viewModel: SessionsViewModel

    init() {
        viewModel = SessionsViewModel(
            session: SessionStore(auth: auth, favourites: FavouritesStore(repository: FakeFavouritesRepository())))
    }

    static func device(_ id: String, used: TimeInterval, current: Bool = false, name: String? = nil) -> DeviceSession {
        DeviceSession(
            id: id, deviceName: name ?? "Device \(id)", createdAt: Date(timeIntervalSince1970: 0),
            lastUsedAt: Date(timeIntervalSince1970: used), isCurrent: current)
    }

    @Test("load puts the current device first, then newest activity first")
    func loadSorts() async {
        #expect(viewModel.phase == .loading)
        let (a, b, c) = (Self.device("a", used: 10), Self.device("b", used: 30), Self.device("c", used: 5, current: true))
        auth.sessionsResult = .success([a, b, c])
        await viewModel.load()
        #expect(viewModel.phase == .loaded([c, b, a]))
    }

    @Test("load failure shows failed, retry shows the list")
    func loadFailedThenRetry() async {
        auth.sessionsResult = .failure(.noConnection)
        await viewModel.load()
        #expect(viewModel.phase == .failed(.noConnection))
        let a = Self.device("a", used: 1)
        auth.sessionsResult = .success([a])
        await viewModel.load()
        #expect(viewModel.phase == .loaded([a]))
        #expect(viewModel.error == nil)
    }

    @Test("refresh failure keeps the list and sets error")
    func refreshFailureKeepsList() async {
        let a = Self.device("a", used: 1)
        auth.sessionsResult = .success([a])
        await viewModel.load()
        auth.sessionsResult = .failure(.noConnection)
        await viewModel.load()
        #expect(viewModel.phase == .loaded([a]))
        #expect(viewModel.error == .noConnection)
    }

    @Test("revoking the current device does nothing")
    func revokeCurrentIgnored() async {
        let current = Self.device("a", used: 1, current: true)
        auth.sessionsResult = .success([current])
        await viewModel.load()
        await viewModel.revoke(current)
        #expect(auth.revokedIds.isEmpty)
        #expect(viewModel.phase == .loaded([current]))
    }

    @Test("revoke success removes the device")
    func revokeSuccess() async {
        let (a, b) = (Self.device("a", used: 2, current: true), Self.device("b", used: 1))
        auth.sessionsResult = .success([a, b])
        await viewModel.load()
        await viewModel.revoke(b)
        #expect(auth.revokedIds == ["b"])
        #expect(viewModel.phase == .loaded([a]))
        #expect(viewModel.revokingId == nil)
        #expect(viewModel.error == nil)
    }

    @Test("revoke 404 counts as success")
    func revokeNotFound() async {
        let (a, b) = (Self.device("a", used: 2, current: true), Self.device("b", used: 1))
        auth.sessionsResult = .success([a, b])
        await viewModel.load()
        auth.revokeResult = .failure(.notFound)
        await viewModel.revoke(b)
        #expect(viewModel.phase == .loaded([a]))
        #expect(viewModel.error == nil)
    }

    @Test("revoke error keeps the list and sets error")
    func revokeError() async {
        let (a, b) = (Self.device("a", used: 2, current: true), Self.device("b", used: 1))
        auth.sessionsResult = .success([a, b])
        await viewModel.load()
        auth.revokeResult = .failure(.server(status: 500, code: nil))
        await viewModel.revoke(b)
        #expect(viewModel.phase == .loaded([a, b]))
        #expect(viewModel.error == .server(status: 500, code: nil))
        #expect(viewModel.revokingId == nil)
    }
}
