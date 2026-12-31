import Foundation
import Observation
import Types
import os

/// Giao diện của user đang đăng nhập, sống cùng app (docs backend). Vẽ theo `effective`; bản gần nhất lưu trên máy
/// nên mở app lúc mất mạng vẫn đúng. Cờ `appearance` tắt → như chưa có gì.
@MainActor @Observable
public final class AppearanceStore {
    /// Bản gần nhất của server cho user hiện tại.
    private var latest: Appearance?

    /// nil khi cờ tắt, chưa đăng nhập hoặc chưa biết.
    public var appearance: Appearance? { isEnabled() ? latest : nil }
    /// Id đang được hưởng; nil = mặc định.
    public var themeId: String? { appearance?.effective.themeId }
    public var frameId: String? { appearance?.effective.frameId }
    public var avatarImageURL: URL? { appearance?.avatarImageURL }
    /// Chỉ bản server đã trả trong lần chạy này (không phải bản lưu).
    public var confirmed: Appearance? { isConfirmed ? appearance : nil }
    /// Có bản mới hoặc đổi user.
    @ObservationIgnored public var onChange: (@MainActor () -> Void)?
    @ObservationIgnored private var isConfirmed = false

    @ObservationIgnored private let repository: any AppearanceRepository
    @ObservationIgnored private let currentUserId: @MainActor () -> String?
    @ObservationIgnored private let isEnabled: @MainActor () -> Bool
    @ObservationIgnored private var userId: String?
    /// Tăng mỗi lần đổi user.
    @ObservationIgnored private var userGeneration = 0
    /// Tăng mỗi lần bắt đầu tải hoặc có bản mới: câu trả lời cũ hơn bị bỏ.
    @ObservationIgnored private var revision = 0
    private let log = Logger(subsystem: "pokepoke", category: "Appearance")

    public init(
        repository: any AppearanceRepository, userId: @escaping @MainActor () -> String?,
        isEnabled: @escaping @MainActor () -> Bool
    ) {
        self.repository = repository
        currentUserId = userId
        self.isEnabled = isEnabled
        restore()
    }

    /// Đăng nhập / đăng xuất / 401: về mặc định ngay. Đăng xuất thì xóa luôn bản lưu.
    public func userChanged() {
        userGeneration += 1
        revision += 1
        isConfirmed = false
        restore()
        onChange?()
    }

    /// Mở app, vào foreground, gói đổi, mở màn. Lỗi: giữ bản đang có, trả lỗi để màn chọn hiện.
    @discardableResult
    public func refresh() async -> AppError? {
        guard userId != nil, isEnabled() else { return nil }
        revision += 1
        let current = revision
        do throws(AppError) {
            let fresh = try await repository.appearance()
            guard current == revision else { return nil }
            apply(fresh)
            return nil
        } catch .cancelled {
            return nil
        } catch {
            guard current == revision else { return nil }
            log.error("appearance lỗi: \(String(describing: error))")
            return error
        }
    }

    /// nil = user đã đổi trong lúc chờ, bỏ kết quả.
    public func save(_ selection: AppearanceSelection) async throws(AppError) -> AppearanceUpdateOutcome? {
        guard userId != nil else { return nil }
        let generation = userGeneration
        revision += 1  // lần tải đang bay không được ghi đè lựa chọn mới
        let outcome: AppearanceUpdateOutcome
        do throws(AppError) {
            outcome = try await repository.update(selection)
        } catch {
            guard generation == userGeneration else { return nil }
            throw error
        }
        guard generation == userGeneration else { return nil }
        if case .saved(let saved) = outcome {
            revision += 1
            apply(saved)
        }
        return outcome
    }

    private func apply(_ value: Appearance) {
        guard let userId else { return }
        latest = value
        isConfirmed = true
        repository.saveAppearance(value, userId: userId)
        onChange?()
    }

    private func restore() {
        userId = currentUserId()
        if let userId {
            latest = repository.savedAppearance(userId: userId)
        } else {
            latest = nil
            repository.clearSavedAppearance()
        }
    }
}
