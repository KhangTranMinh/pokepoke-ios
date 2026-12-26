import Synchronization

/// Hàm được gắn sau: nơi gọi có trước, nơi xử lý tạo sau. Chưa gắn thì trả `fallback`.
final class DeferredHandler<Input: Sendable, Output: Sendable>: Sendable {
    private let fallback: Output
    private let handler = Mutex<(@Sendable (Input) async -> Output)?>(nil)

    init(fallback: Output) { self.fallback = fallback }

    func set(_ handler: @escaping @Sendable (Input) async -> Output) { self.handler.withLock { $0 = handler } }

    func callAsFunction(_ input: Input) async -> Output {
        guard let handler = handler.withLock({ $0 }) else { return fallback }
        return await handler(input)
    }
}
