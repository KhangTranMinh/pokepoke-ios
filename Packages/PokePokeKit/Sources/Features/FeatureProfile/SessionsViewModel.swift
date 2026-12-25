import Domain
import Observation
import SharedState
import Types

@MainActor @Observable
public final class SessionsViewModel {
    public enum Phase: Equatable {
        case loading
        case loaded([DeviceSession])
        case failed(AppError)
    }

    public private(set) var phase: Phase = .loading
    public private(set) var revokingId: String?
    /// Phiên đang chờ xác nhận đăng xuất (alert).
    public var confirming: DeviceSession?
    public var error: AppError?

    @ObservationIgnored private let session: SessionStore

    public init(session: SessionStore) { self.session = session }

    /// `.task`, Retry, `.refreshable`. Đã có dữ liệu mà lỗi → giữ list, đặt `error`.
    public func load() async {
        do throws(AppError) {
            let devices = try await session.sessions()
            phase = .loaded(Self.sorted(devices))
        } catch .cancelled {
        } catch {
            if case .loaded = phase { self.error = error } else { phase = .failed(error) }
        }
    }

    public func revoke(_ device: DeviceSession) async {
        guard !device.isCurrent else { return }
        revokingId = device.id
        defer { revokingId = nil }
        do throws(AppError) {
            try await session.revokeSession(id: device.id)
            remove(device)
        } catch .notFound {
            remove(device)
        } catch .cancelled {
        } catch {
            self.error = error
        }
    }

    private func remove(_ device: DeviceSession) {
        if case .loaded(let devices) = phase { phase = .loaded(devices.filter { $0.id != device.id }) }
    }

    /// Thiết bị này trước, rồi lần dùng gần nhất giảm dần.
    static func sorted(_ devices: [DeviceSession]) -> [DeviceSession] {
        devices.sorted { lhs, rhs in
            if lhs.isCurrent != rhs.isCurrent { return lhs.isCurrent }
            return lhs.lastUsedAt > rhs.lastUsedAt
        }
    }
}
