import Domain
import Observation
import Types
import os

/// Số dư credit của user đang đăng nhập (api.md §14.3), dùng chung toàn app. Không bao giờ tự cộng trừ.
@MainActor @Observable
public final class CreditStore {
    /// Lấy trước khi gửi một request có trả `creditBalance`: đổi user trong lúc chờ thì kết quả bị bỏ.
    public struct Ticket: Sendable {
        fileprivate let user: Int
    }

    /// nil = chưa biết.
    public private(set) var balance: Int?
    /// Lần tải gần nhất lỗi: `balance` là bản đã lưu, chưa cập nhật.
    public private(set) var isStale = false

    @ObservationIgnored private let repository: any CreditRepository
    @ObservationIgnored private let currentUserId: @MainActor () -> String?
    @ObservationIgnored private var userId: String?
    /// Tăng mỗi lần đổi user.
    @ObservationIgnored private var userGeneration = 0
    /// Tăng mỗi lần bắt đầu tải hoặc có số mới: kết quả tải cũ hơn bị bỏ.
    @ObservationIgnored private var revision = 0
    private let log = Logger(subsystem: "pokepoke", category: "Credit")

    public init(repository: any CreditRepository, userId: @escaping @MainActor () -> String?) {
        self.repository = repository
        currentUserId = userId
        restore()
    }

    /// Đăng nhập / đăng xuất / 401. Đăng xuất thì xóa luôn bản lưu.
    public func userChanged() {
        userGeneration += 1
        revision += 1
        restore()
    }

    public func refresh() async {
        guard userId != nil else { return }
        revision += 1
        let current = revision
        do throws(AppError) {
            let fresh = try await repository.balance()
            guard current == revision else { return }
            apply(fresh)
        } catch .cancelled {
        } catch {
            guard current == revision else { return }
            isStale = true
            log.error("credit lỗi: \(String(describing: error))")
        }
    }

    public func ticket() -> Ticket { Ticket(user: userGeneration) }

    /// Response của tính năng khác có `creditBalance` (api.md §14.3): dùng luôn.
    public func update(balance: Int, ticket: Ticket) {
        guard ticket.user == userGeneration, userId != nil else { return }
        revision += 1
        apply(balance)
    }

    private func apply(_ value: Int) {
        guard let userId else { return }
        balance = value
        isStale = false
        repository.saveBalance(value, userId: userId)
    }

    private func restore() {
        userId = currentUserId()
        isStale = false
        if let userId {
            balance = repository.savedBalance(userId: userId)
        } else {
            balance = nil
            repository.clearSavedBalance()
        }
    }
}
