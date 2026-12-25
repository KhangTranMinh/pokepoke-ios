import Domain
import Foundation
import Observation
import Types
import os

/// Cờ tính năng (api.md §13), dùng chung toàn app. Vẽ từ bản đã lưu; chưa có bản nào thì mọi tính năng tắt.
@MainActor @Observable
public final class FeatureFlagsStore {
    public static let minimumInterval: TimeInterval = 5 * 60

    private var values: [String: Bool]
    private var forced: [String: Bool]
    /// Gọi sau mỗi lần cờ có thể đã đổi (AppContainer nối vào Router).
    @ObservationIgnored public var onChange: @MainActor () -> Void = {}

    @ObservationIgnored private let repository: any FeatureFlagsRepository
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private var loading: Task<Void, Never>?
    /// Tăng mỗi lần bắt đầu tải: kết quả của lần tải cũ (vd. trước khi đăng nhập) bị bỏ.
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var lastSuccess: Date?
    private let log = Logger(subsystem: "pokepoke", category: "FeatureFlags")

    public init(repository: any FeatureFlagsRepository, now: @escaping @Sendable () -> Date = Date.init) {
        self.repository = repository
        self.now = now
        values = repository.cached()
        forced = repository.overrides()
    }

    public func isEnabled(_ feature: AppFeature) -> Bool { forcedValue(for: feature) ?? serverValue(feature) }
    /// Chưa từng tải được cờ nào và không ép: chưa biết tính năng bật hay tắt (`isEnabled` vẫn là false).
    public func isUnknown(_ feature: AppFeature) -> Bool { values.isEmpty && forced[feature.rawValue] == nil }
    public func serverValue(_ feature: AppFeature) -> Bool { values[feature.rawValue] ?? false }
    public func forcedValue(for feature: AppFeature) -> Bool? { forced[feature.rawValue] }

    /// Ép bật / tắt trên máy; nil = theo server.
    public func setOverride(_ value: Bool?, for feature: AppFeature) {
        forced[feature.rawValue] = value
        repository.saveOverrides(forced)
        onChange()
    }

    /// Lúc mở app. Đang tải → chờ chung lần đó.
    public func refresh() async { await (loading ?? reload()).value }

    /// Khi vào foreground: chỉ tải nếu lần thành công gần nhất đã cách từ 5 phút.
    public func refreshIfStale() async {
        if let lastSuccess {
            let elapsed = now().timeIntervalSince(lastSuccess)
            if elapsed >= 0, elapsed < Self.minimumInterval { return }
        }
        await refresh()
    }

    /// Luôn tải mới (đổi user, bị 403). Lỗi → giữ bản đang có.
    @discardableResult
    public func reload() -> Task<Void, Never> {
        generation += 1
        lastSuccess = nil
        let current = generation
        let task = Task { await load(current) }
        loading = task
        return task
    }

    /// Một API trả `403 feature_disabled` (api.md §13.3): tắt cờ đó ngay rồi tải lại.
    public func disable(key: String?) {
        if let key, AppFeature(rawValue: key) != nil {
            values[key] = false
            repository.save(values)
            onChange()
        }
        reload()
    }

    /// Chờ lần tải đang chạy (nếu có), tối đa `timeout`. Không huỷ lần tải.
    public func waitForPendingLoad(timeout: Duration = .seconds(3)) async {
        guard let loading else { return }
        let (stream, continuation) = AsyncStream.makeStream(of: Void.self)
        Task {
            await loading.value
            continuation.finish()
        }
        let timer = Task {
            try? await Task.sleep(for: timeout)
            continuation.finish()
        }
        for await _ in stream {}
        timer.cancel()
    }

    private func load(_ current: Int) async {
        do throws(AppError) {
            let fresh = try await repository.fetch()
            guard current == generation else { return }
            values = fresh
            repository.save(fresh)
            lastSuccess = now()
            loading = nil
            onChange()
        } catch .cancelled {
            if current == generation { loading = nil }
        } catch {
            if current == generation { loading = nil }
            log.error("features lỗi: \(String(describing: error))")
        }
    }
}
