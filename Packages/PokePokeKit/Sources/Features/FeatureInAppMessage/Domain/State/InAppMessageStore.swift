import Foundation
import Observation
import Types
import os

/// Tin in-app của user đang đăng nhập (api.md §21.1, §21.2), sống cùng app. Tối đa một tin mỗi lần mở app; chỉ
/// hiện khi `canPresent`, chưa được thì giữ và thử lại mỗi giây. Trạng thái của tin gửi qua hàng chờ lưu theo user,
/// không liên quan công tắc theo dõi hành vi.
@MainActor @Observable
public final class InAppMessageStore {
    /// Header `X-InApp-Pending` gộp: tối đa một lần tải trong khoảng này.
    public static let headerInterval: TimeInterval = 10
    public static let retryInterval: Duration = .seconds(1)

    public private(set) var presented: PresentedInAppMessage?

    @ObservationIgnored private let repository: any InAppMessageRepository
    @ObservationIgnored private let currentUserId: @MainActor () -> String?
    @ObservationIgnored private let isEnabled: @MainActor () -> Bool
    /// Màn hiện tại cho phép chen một tin vào (không onboarding / quiz / thanh toán, không sheet, alert nào).
    @ObservationIgnored private let canPresent: @MainActor () -> Bool
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private let sleep: @Sendable (Duration) async throws -> Void
    @ObservationIgnored private var userId: String?
    /// Tăng mỗi lần đổi user.
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var waiting: [InAppMessage] = []
    @ObservationIgnored private var isActive = false
    @ObservationIgnored private var hasShownThisOpen = false
    @ObservationIgnored private var isLoading = false
    @ObservationIgnored private var isFlushing = false
    @ObservationIgnored private var lastLoad: Date?
    @ObservationIgnored private var headerLoad: Task<Void, Never>?
    @ObservationIgnored private var presenting: Task<Void, Never>?
    private let log = Logger(subsystem: "pokepoke", category: "InAppMessage")

    public init(
        repository: any InAppMessageRepository, userId: @escaping @MainActor () -> String?,
        isEnabled: @escaping @MainActor () -> Bool, canPresent: @escaping @MainActor () -> Bool,
        now: @escaping @Sendable () -> Date = Date.init,
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.repository = repository
        currentUserId = userId
        self.isEnabled = isEnabled
        self.canPresent = canPresent
        self.now = now
        self.sleep = sleep
        self.userId = userId()
    }

    // MARK: - Vòng đời

    public func becameActive() {
        isActive = true
        present()
    }

    public func resignedActive() { isActive = false }

    /// Lần mở sau được hiện một tin mới.
    public func enteredBackground() {
        isActive = false
        hasShownThisOpen = false
    }

    /// Đăng nhập / đăng xuất / 401: đóng tin đang hiện, bỏ mọi thứ của user trước.
    public func userChanged() {
        generation += 1
        userId = currentUserId()
        clear()
        isLoading = false
        isFlushing = false
        lastLoad = nil
        headerLoad?.cancel()
        headerLoad = nil
    }

    public func flagsChanged() {
        if !isEnabled() { clear() }
    }

    private func clear() {
        presented = nil
        waiting = []
        presenting?.cancel()
        presenting = nil
    }

    // MARK: - Tải

    /// Response bất kỳ có `X-InApp-Pending: 1`. Đã hiện tin của lần mở này thì không cần tải.
    public func headerSeen() {
        guard userId != nil, isEnabled(), headerLoad == nil, !hasShownThisOpen else { return }
        let elapsed = lastLoad.map { now().timeIntervalSince($0) } ?? Self.headerInterval
        let delay = max(0, Self.headerInterval - elapsed)
        let sleep = sleep
        headerLoad = Task { [weak self] in
            if delay > 0 { do { try await sleep(.seconds(delay)) } catch { return } }
            guard !Task.isCancelled else { return }
            self?.headerLoad = nil
            await self?.load()
        }
    }

    /// Vào foreground, đăng nhập xong, header. Gửi bù trước để server không trả lại tin đã hiện.
    public func load() async {
        await flush()
        guard userId != nil, isEnabled(), !isLoading else { return }
        isLoading = true
        lastLoad = now()
        let current = generation
        do throws(AppError) {
            let messages = try await repository.messages()
            guard current == generation, let userId, isEnabled() else { return finishLoading(current) }
            let shown = repository.history(userId: userId).shownIds
            waiting = messages.filter { !shown.contains($0.id) && $0.expiresAt > now() }
            present()
        } catch {
            log.error("in-app lỗi: \(String(describing: error))")
        }
        finishLoading(current)
    }

    private func finishLoading(_ current: Int) {
        if current == generation { isLoading = false }
    }

    // MARK: - Hiện

    /// Màn vừa đổi: tin đang chờ thử hiện; tin đang hiện mà màn không còn cho phép thì gỡ (đã tính là hiện).
    public func screenChanged(blocksShownMessage: Bool) {
        if blocksShownMessage { presented = nil }
        present()
    }

    private func present() {
        guard presenting == nil, presented == nil, !hasShownThisOpen, isActive, !waiting.isEmpty else { return }
        let current = generation
        presenting = Task { [weak self] in
            await self?.presentWhenAllowed(current)
            if self?.generation == current { self?.presenting = nil }
        }
    }

    private func presentWhenAllowed(_ current: Int) async {
        var images: [String: Data?] = [:]
        while !Task.isCancelled, current == generation, isActive, !hasShownThisOpen {
            waiting.removeAll { $0.expiresAt <= now() }
            guard let message = waiting.first else { return }
            if canPresent() {
                guard let image = images[message.id] else {
                    if let url = message.imageURL {
                        images[message.id] = .some(await repository.image(at: url))
                    } else {
                        images[message.id] = .some(nil)
                    }
                    continue  // trong lúc tải mọi điều kiện có thể đã đổi: xét lại
                }
                show(PresentedInAppMessage(message: message, imageData: image))
                return
            }
            do { try await sleep(Self.retryInterval) } catch { return }
        }
    }

    private func show(_ message: PresentedInAppMessage) {
        hasShownThisOpen = true
        waiting = []
        presented = message
        record(.shown, messageId: message.message.id)
    }

    // MARK: - Người dùng

    /// Bấm nút của tin. Trả link để app mở (nil = chỉ đóng).
    public func clicked() -> String? {
        guard let message = presented?.message else { return nil }
        presented = nil
        record(.clicked, messageId: message.id)
        return message.link
    }

    public func dismissed() {
        guard let message = presented?.message else { return }
        presented = nil
        record(.dismissed, messageId: message.id)
    }

    // MARK: - Gửi trạng thái

    private func record(_ action: InAppMessageAction, messageId: String) {
        guard let userId else { return }
        var history = repository.history(userId: userId)
        history.record(action, messageId: messageId)
        repository.saveHistory(history, userId: userId)  // lưu trước khi gửi: app bị tắt vẫn gửi bù
        Task { await flush() }
    }

    /// Gửi hàng chờ của user hiện tại, đúng thứ tự. Lỗi tạm thời thì dừng, lần sau gửi tiếp.
    public func flush() async {
        guard let userId, !isFlushing else { return }
        isFlushing = true
        let current = generation
        while current == generation, let next = repository.history(userId: userId).outbox.first {
            do throws(AppError) {
                try await repository.send(next)
            } catch {
                // Đổi user giữa chừng: câu trả lời không nói gì về hàng chờ này.
                guard current == generation else { break }
                switch error {
                case .notFound, .server(status: 400, _): break  // gửi lại cũng vậy: bỏ
                default:
                    isFlushing = false
                    return
                }
            }
            var history = repository.history(userId: userId)
            history.remove(next)
            repository.saveHistory(history, userId: userId)
        }
        if current == generation { isFlushing = false }
    }
}
