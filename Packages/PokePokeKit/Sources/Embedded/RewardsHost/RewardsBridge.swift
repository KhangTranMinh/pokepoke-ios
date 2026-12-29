import Foundation
import Networking
import PokePokeRewards
import Synchronization
import Types

/// Cầu nối HostApi của trang CMP (`pokepoke-crossplatform/docs/host-api.md`, mục iOS) qua `HTTPClient`:
/// có Bearer, refresh, header như mọi request của app; trang chỉ nhận mã trạng thái và body.
///
/// Gọi được từ mọi luồng. Request chạy và `completion` được gọi trên MainActor, mỗi `send` đúng một lần.
public final class RewardsBridge: NSObject, IosHostApi, Sendable {
    private struct State {
        var isClosed = false
        var holdsExchange = false
        var tasks: [UUID: Task<Void, Never>] = [:]
    }

    private let client: HTTPClient
    private let state = Mutex(State())

    public init(client: HTTPClient) {
        self.client = client
    }

    public func send(method: String, path: String, body: String?, completion: HostCompletion) -> any HostRequest {
        // HostCompletion là object Kotlin, gọi được từ mọi luồng (host-api.md) nhưng không khai Sendable.
        nonisolated(unsafe) let completion = completion
        return start(method: method, path: path, body: body) { reply in
            switch reply {
            case .response(let status, let body): completion.success(status: Int32(status), body: body)
            case .networkError: completion.networkError()
            case .failure(let message): completion.failure(message: message)
            }
        }
    }

    /// Phần Swift của `send` (`HostCompletion` chỉ Kotlin tạo được nên test gọi hàm này).
    func start(
        method: String, path: String, body: String?, reply: @escaping @Sendable (RewardsReply) -> Void
    ) -> RewardsRequest {
        guard let allowed = Self.allowedMethod(method, path: path) else {
            reply(.failure("Not allowed: \(method) \(path)"))
            return RewardsRequest(task: nil)
        }
        if path == "v1/me/checkout" { state.withLock { $0.holdsExchange = true } }
        let request = HTTPRequest(allowed, path, body: body.map { Data($0.utf8) })
        let id = UUID()
        let task = state.withLock { state -> Task<Void, Never>? in
            guard !state.isClosed else { return nil }
            let task = Task { @MainActor [client, weak self] in
                let result = await Self.perform(request, client: client)
                self?.finished(id)
                reply(result)
            }
            state.tasks[id] = task
            return task
        }
        if task == nil { reply(.failure("Page closed")) }
        return RewardsRequest(task: task)
    }

    private static func perform(_ request: HTTPRequest, client: HTTPClient) async -> RewardsReply {
        // Huỷ trước khi kịp chạy thì không gửi; huỷ giữa chừng thì không trả response.
        guard !Task.isCancelled else { return .failure("Cancelled") }
        do throws(AppError) {
            let response = try await client.sendRaw(request)
            guard !Task.isCancelled else { return .failure("Cancelled") }
            let body = response.body.isEmpty ? nil : String(data: response.body, encoding: .utf8)
            return .response(status: response.status, body: body)
        } catch .cancelled {
            return .failure("Cancelled")
        } catch .noConnection {
            return .networkError
        } catch .server(let status, _) {
            return .response(status: status, body: nil)  // refresh token lỗi 429 / 5xx
        } catch {
            return .failure("Request failed")
        }
    }

    /// Đã gửi đơn đổi quà và trang chưa sang màn nào khác: đang gửi, chưa rõ kết quả hay đang hiện thẻ nhận
    /// được. Lúc này không được dựng lại trang.
    var holdsExchange: Bool { state.withLock { $0.holdsExchange } }

    /// Trang báo sang màn khác: lần đổi quà đã xong.
    func exchangeLeft() { state.withLock { $0.holdsExchange = false } }

    /// Trang đóng: huỷ mọi request đang chạy, không nhận request mới.
    public func close() {
        let tasks = state.withLock { state in
            state.isClosed = true
            return Array(state.tasks.values)
        }
        for task in tasks { task.cancel() }
    }

    private func finished(_ id: UUID) {
        state.withLock { $0.tasks[id] = nil }
    }

    /// Chỉ các đường dẫn của api.md §18, `v1/me/credit`, `v1/features`, đúng method; không query, không "/" đầu.
    static func allowedMethod(_ method: String, path: String) -> HTTPMethod? {
        guard let method = HTTPMethod(rawValue: method) else { return nil }
        let isAllowed =
            switch method {
            case .get: ["v1/features", "v1/me/credit", "v1/rewards", "v1/me/cart", "v1/me/rewards"].contains(path)
            case .post: path == "v1/me/checkout"
            case .put, .delete: path.wholeMatch(of: /v1\/me\/cart\/items\/[0-9]+/) != nil
            case .patch: false
            }
        return isAllowed ? method : nil
    }
}

/// Kết quả của một `send`, đúng ba hàm của `HostCompletion`.
enum RewardsReply: Equatable, Sendable {
    case response(status: Int, body: String?)
    case networkError
    case failure(String)
}

/// Handle trả cho trang để huỷ một request.
final class RewardsRequest: NSObject, HostRequest, Sendable {
    let task: Task<Void, Never>?

    init(task: Task<Void, Never>?) {
        self.task = task
    }

    func cancel() {
        task?.cancel()
    }
}
