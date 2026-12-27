import Foundation
import InAppMessageDomain
import Synchronization
import Types

public final class FakeInAppMessageRepository: InAppMessageRepository {
    private struct State {
        var messages: Result<[InAppMessage], AppError> = .success([])
        var messageCalls = 0
        var messagesGate: Gate?
        var sendResult: Result<Void, AppError> = .success(())
        var sent: [PendingInAppMessageAction] = []
        var sendGate: Gate?
        var image: Data?
        var imageCalls = 0
        var promotions: Result<Bool, AppError> = .success(true)
        var setResult: Result<Bool, AppError>?
        var setGate: Gate?
        var sets: [Bool] = []
        var histories: [String: InAppMessageHistory] = [:]
    }
    private let state = Mutex(State())

    public init(messages: [InAppMessage] = []) { state.withLock { $0.messages = .success(messages) } }

    public func set(messages: Result<[InAppMessage], AppError>, gate: Gate? = nil) {
        state.withLock {
            $0.messages = messages
            $0.messagesGate = gate
        }
    }
    public func set(sendResult: Result<Void, AppError>, gate: Gate? = nil) {
        state.withLock {
            $0.sendResult = sendResult
            $0.sendGate = gate
        }
    }
    public func set(image: Data?) { state.withLock { $0.image = image } }
    public func set(promotions: Result<Bool, AppError>) { state.withLock { $0.promotions = promotions } }
    public func set(saving: Result<Bool, AppError>, gate: Gate? = nil) {
        state.withLock {
            $0.setResult = saving
            $0.setGate = gate
        }
    }

    public var messageCalls: Int { state.withLock { $0.messageCalls } }
    public var imageCalls: Int { state.withLock { $0.imageCalls } }
    /// Mọi lần gọi gửi, kể cả lần lỗi.
    public var sent: [PendingInAppMessageAction] { state.withLock { $0.sent } }
    public var sets: [Bool] { state.withLock { $0.sets } }

    public func messages() async throws(AppError) -> [InAppMessage] {
        let (result, gate) = state.withLock {
            $0.messageCalls += 1
            return ($0.messages, $0.messagesGate)
        }
        await gate?.wait()
        return try result.get()
    }

    public func send(_ pending: PendingInAppMessageAction) async throws(AppError) {
        let (result, gate) = state.withLock {
            $0.sent.append(pending)
            return ($0.sendResult, $0.sendGate)
        }
        await gate?.wait()
        try result.get()
    }

    public func image(at url: URL) async -> Data? {
        state.withLock {
            $0.imageCalls += 1
            return $0.image
        }
    }

    public func promotionsEnabled() async throws(AppError) -> Bool { try state.withLock { $0.promotions }.get() }

    public func setPromotionsEnabled(_ enabled: Bool) async throws(AppError) -> Bool {
        let (result, gate) = state.withLock {
            $0.sets.append(enabled)
            return ($0.setResult ?? .success(enabled), $0.setGate)
        }
        await gate?.wait()
        return try result.get()
    }

    public func history(userId: String) -> InAppMessageHistory { state.withLock { $0.histories[userId] ?? InAppMessageHistory() } }
    public func saveHistory(_ history: InAppMessageHistory, userId: String) { state.withLock { $0.histories[userId] = history } }
}
