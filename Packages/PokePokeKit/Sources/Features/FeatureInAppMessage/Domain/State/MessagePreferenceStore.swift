import Foundation
import Observation
import Types

/// Công tắc "tin khuyến khích" của user đang đăng nhập (api.md §21.3): đổi ngay, lỗi thì trả về như cũ.
@MainActor @Observable
public final class MessagePreferenceStore {
    /// nil = chưa biết.
    public private(set) var promotions: Bool?
    public private(set) var isSaving = false
    public var error: AppError?

    @ObservationIgnored private let repository: any InAppMessageRepository
    @ObservationIgnored private var generation = 0

    public init(repository: any InAppMessageRepository) { self.repository = repository }

    public func userChanged() {
        generation += 1
        promotions = nil
        isSaving = false
        error = nil
    }

    /// Mở màn Me. Lỗi: giữ giá trị đang có.
    public func load() async {
        guard !isSaving else { return }
        let current = generation
        guard let value = try? await repository.promotionsEnabled(), current == generation, !isSaving else { return }
        promotions = value
    }

    public func set(_ enabled: Bool) async {
        guard let previous = promotions, previous != enabled, !isSaving else { return }
        promotions = enabled
        isSaving = true
        let current = generation
        do throws(AppError) {
            let saved = try await repository.setPromotionsEnabled(enabled)
            guard current == generation else { return }
            promotions = saved
        } catch {
            guard current == generation else { return }
            promotions = previous
            if error != .cancelled { self.error = error }
        }
        isSaving = false
    }
}
