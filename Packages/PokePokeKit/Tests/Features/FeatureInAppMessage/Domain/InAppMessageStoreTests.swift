import Foundation
import InAppMessageDomain
import Synchronization
import TestSupport
import Testing
import Types

private let start = Date(timeIntervalSince1970: 1_800_000_000)

private func message(_ id: String, image: String? = nil, expires: TimeInterval = 3600) -> InAppMessage {
    InAppMessage(
        id: id, title: "t\(id)", body: "b", imageURL: image.flatMap(URL.init(string:)), buttonText: "Go", link: "quiz",
        expiresAt: start.addingTimeInterval(expires))
}

private func shown(_ id: String) -> PendingInAppMessageAction { PendingInAppMessageAction(messageId: id, action: .shown) }

/// Giờ điều khiển bằng tay.
private final class Clock: Sendable {
    private let value = Mutex(start)
    var now: Date { value.withLock { $0 } }
    func advance(_ seconds: TimeInterval) { value.withLock { $0 = $0.addingTimeInterval(seconds) } }
}

@MainActor private final class Setup {
    var userId: String? = "u1"
    var isEnabled = true
    var isAllowed = true
    let repository: FakeInAppMessageRepository
    let sleeper = ManualSleeper()
    let clock = Clock()
    private(set) var store: InAppMessageStore!

    init(_ messages: [InAppMessage] = [message("1"), message("2")]) {
        repository = FakeInAppMessageRepository(messages: messages)
        let clock = clock
        let sleeper = sleeper
        store = InAppMessageStore(
            repository: repository, userId: { [unowned self] in userId }, isEnabled: { [unowned self] in isEnabled },
            canPresent: { [unowned self] in isAllowed }, now: { clock.now },
            sleep: { try await sleeper.sleep($0) })
    }

    var shownId: String? { store.presented?.message.id }

    /// Mở app: active rồi tải.
    func open() async {
        store.becameActive()
        await store.load()
        await settle()
    }

    func settle() async { try? await Task.sleep(for: .milliseconds(30)) }

    func changeUser(_ id: String?) {
        userId = id
        store.userChanged()
    }
}

@Suite("In-app message store (api.md §21)")
@MainActor struct InAppMessageStoreTests {
    @Test("shows the first message, reports it and shows no second one until the next app open")
    func onePerOpen() async {
        let test = Setup()
        await test.open()
        #expect(test.shownId == "1")
        #expect(test.repository.sent == [shown("1")])
        test.store.dismissed()
        await test.store.load()
        await test.settle()
        #expect(test.shownId == nil)
        #expect(test.repository.sent == [shown("1"), PendingInAppMessageAction(messageId: "1", action: .dismissed)])
        test.store.enteredBackground()
        await test.open()
        #expect(test.shownId == "2")  // tin 1 không hiện lại
    }

    @Test("waits for an allowed screen instead of dropping the message")
    func forbidden() async {
        let test = Setup()
        test.isAllowed = false
        await test.open()
        #expect(test.shownId == nil)
        #expect(test.repository.sent.isEmpty)
        #expect(test.sleeper.durations == [InAppMessageStore.retryInterval])
        test.isAllowed = true
        test.sleeper.tick()
        await test.settle()
        #expect(test.shownId == "1")
    }

    @Test("a shown message is hidden when the screen turns forbidden, without a second report")
    func turnsForbidden() async {
        let test = Setup()
        await test.open()
        test.isAllowed = false
        test.store.screenChanged(blocksShownMessage: true)
        #expect(test.shownId == nil)
        #expect(test.repository.sent == [shown("1")])
    }

    @Test("an image that fails still shows the message; a good one comes with it", arguments: [nil, Data([1, 2])])
    func image(data: Data?) async {
        let test = Setup([message("1", image: "https://example.test/a.png")])
        test.repository.set(image: data)
        await test.open()
        #expect(test.shownId == "1")
        #expect(test.store.presented?.imageData == data)
        #expect(test.repository.imageCalls == 1)
    }

    @Test("an expired message is not shown, also when it expires while waiting")
    func expiry() async {
        let old = Setup([message("1", expires: -1), message("2")])
        await old.open()
        #expect(old.shownId == "2")
        let test = Setup([message("1", expires: 5)])
        test.isAllowed = false
        await test.open()
        test.clock.advance(6)
        test.isAllowed = true
        test.sleeper.tick()
        await test.settle()
        #expect(test.shownId == nil)
        #expect(test.repository.sent.isEmpty)
    }

    @Test("actions that could not be sent go out later, each once; an unknown message is given up")
    func sendLater() async {
        let test = Setup([message("1")])
        test.repository.set(sendResult: .failure(.noConnection))
        await test.open()
        _ = test.store.clicked()
        await test.settle()
        let unsent = [shown("1"), PendingInAppMessageAction(messageId: "1", action: .clicked)]
        #expect(test.repository.history(userId: "u1").outbox == unsent)
        test.repository.set(sendResult: .success(()))
        let before = test.repository.sent.count
        await test.store.flush()
        await test.store.flush()
        #expect(Array(test.repository.sent.dropFirst(before)) == unsent)
        #expect(test.repository.history(userId: "u1").outbox.isEmpty)

        let gone = Setup([message("1")])
        gone.repository.set(sendResult: .failure(.notFound))
        await gone.open()
        #expect(gone.repository.history(userId: "u1").outbox.isEmpty)
        #expect(gone.repository.history(userId: "u1").shownIds == ["1"])
    }

    @Test("repeated headers are merged into one load per 10 seconds")
    func headerMerged() async {
        let test = Setup([])
        for _ in 0..<5 { test.store.headerSeen() }
        await test.settle()
        #expect(test.repository.messageCalls == 1)
        test.clock.advance(3)
        for _ in 0..<5 { test.store.headerSeen() }
        await test.settle()
        #expect(test.repository.messageCalls == 1)
        #expect(test.sleeper.durations == [.seconds(7)])
        test.sleeper.tick()
        await test.settle()
        #expect(test.repository.messageCalls == 2)
    }

    @Test("signed out or flag off: nothing is asked and nothing is shown", arguments: [true, false])
    func off(signedOut: Bool) async {
        let test = Setup()
        if signedOut { test.changeUser(nil) } else { test.isEnabled = false }
        test.store.headerSeen()
        await test.open()
        #expect(test.repository.messageCalls == 0)
        #expect(test.shownId == nil)
    }

    @Test("turning the flag off closes the message")
    func flagTurnedOff() async {
        let test = Setup()
        await test.open()
        test.isEnabled = false
        test.store.flagsChanged()
        #expect(test.shownId == nil)
    }

    @Test("a user switch closes the message and sends nothing of the old user as the new one")
    func userSwitch() async {
        let test = Setup()
        test.repository.set(sendResult: .failure(.noConnection))
        await test.open()
        test.changeUser("u2")
        #expect(test.shownId == nil)
        test.repository.set(sendResult: .success(()))
        let before = test.repository.sent.count
        await test.store.flush()
        #expect(test.repository.sent.count == before)
        #expect(test.repository.history(userId: "u1").outbox == [shown("1")])
        #expect(test.repository.history(userId: "u2").shownIds.isEmpty)
    }

    @Test("a late list of the previous user is dropped")
    func lateList() async {
        let test = Setup()
        let gate = Gate()
        test.repository.set(messages: .success([message("1")]), gate: gate)
        test.store.becameActive()
        let load = Task { await test.store.load() }
        await test.settle()
        test.changeUser("u2")
        await gate.open()
        await load.value
        await test.settle()
        #expect(test.shownId == nil)
    }

    @Test("a send that fails after a user switch keeps the old user's queue")
    func lateSend() async {
        let test = Setup([message("1")])
        let gate = Gate()
        test.repository.set(sendResult: .failure(.notFound), gate: gate)
        await test.open()
        test.changeUser("u2")
        await gate.open()
        await test.settle()
        #expect(test.repository.history(userId: "u1").outbox == [shown("1")])
    }
}
