import Domain
import Foundation
import TestSupport
import Testing
import Types

@testable import SharedState

@MainActor
struct HeartbeatSchedulerTests {
    let repository = FakeHeartbeatRepository()
    let current = Date(timeIntervalSince1970: 10_000)

    func makeScheduler() -> HeartbeatScheduler {
        let current = current
        return HeartbeatScheduler(repository: repository, now: { current })
    }

    func info(locale: String = "en", push: Bool = true) -> HeartbeatDeviceInfo {
        HeartbeatDeviceInfo(
            flavor: "dev", appVersion: "0.1.0", buildNumber: 1, osVersion: "27.0",
            deviceModel: "iPhone (Simulator)", locale: locale, pushEnabled: push)
    }

    func seed(secondsAgo: TimeInterval, signature: String = "u1|en|true") {
        repository.last = HeartbeatRecord(sentAt: current.addingTimeInterval(-secondsAgo), signature: signature)
    }

    @Test("first trigger sends with the installation id and saves the record")
    func firstSend() async {
        await makeScheduler().trigger(info: info(), userId: "u1")
        #expect(repository.sent.count == 1)
        #expect(repository.sent.first?.installationId == "install-1")
        #expect(repository.saved == [HeartbeatRecord(sentAt: Date(timeIntervalSince1970: 10_000), signature: "u1|en|true")])
    }

    @Test("same signature within 15 minutes is skipped")
    func skipped() async {
        seed(secondsAgo: 14 * 60 + 59)
        await makeScheduler().trigger(info: info(), userId: "u1")
        #expect(repository.sent.isEmpty)
    }

    @Test("changed signature sends immediately")
    func changedSignature() async {
        seed(secondsAgo: 10)
        let scheduler = makeScheduler()
        await scheduler.trigger(info: info(), userId: nil)
        await scheduler.trigger(info: info(locale: "vi"), userId: nil)
        await scheduler.trigger(info: info(locale: "vi", push: false), userId: nil)
        #expect(repository.saved.map(\.signature) == ["null|en|true", "null|vi|true", "null|vi|false"])
    }

    @Test("exactly 15 minutes sends")
    func exactlyFifteenMinutes() async {
        seed(secondsAgo: 15 * 60)
        await makeScheduler().trigger(info: info(), userId: "u1")
        #expect(repository.sent.count == 1)
    }

    @Test("a last-sent time in the future does not suppress sending")
    func clockWentBack() async {
        seed(secondsAgo: -60)
        await makeScheduler().trigger(info: info(), userId: "u1")
        #expect(repository.sent.count == 1)
    }

    @Test("failure does not save the last-sent record")
    func failure() async {
        repository.sendError = .noConnection
        await makeScheduler().trigger(info: info(), userId: "u1")
        #expect(repository.sent.count == 1)
        #expect(repository.saved.isEmpty)
        #expect(repository.last == nil)
    }

    @Test("two overlapping triggers send once")
    func overlapping() async {
        let scheduler = makeScheduler()
        async let first: Void = scheduler.trigger(info: info(), userId: "u1")
        async let second: Void = scheduler.trigger(info: info(), userId: "u1")
        _ = await (first, second)
        #expect(repository.sent.count == 1)
        #expect(repository.saved.count == 1)
    }
}
