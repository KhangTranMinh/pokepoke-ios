import Foundation
import Networking
import Synchronization

/// Transport giả: trả response định sẵn theo "METHOD path" (path không có "/" đầu, không query), ghi lại mọi request.
public final class FakeTransport: HTTPTransport {
    public enum Reply: Sendable {
        case json(status: Int, body: String)
        case data(status: Int, body: Data)
        case failure(URLError.Code)
    }

    private let replies = Mutex<[String: Reply]>([:])
    private let sequences = Mutex<[String: [Reply]]>([:])
    private let gates = Mutex<[String: Gate]>([:])
    private let recorded = Mutex<[URLRequest]>([])

    public init() {}

    /// vd. `on("GET v1/pokemon", .json(status: 200, body: fixture("backend_list.json")))`
    public func on(_ key: String, _ reply: Reply) { replies.withLock { $0[key] = reply } }
    /// Trả lần lượt từng reply cho key (reply cuối lặp lại).
    public func onSequence(_ key: String, _ list: [Reply]) { sequences.withLock { $0[key] = list } }
    /// Request tới key này bị giữ lại cho tới khi `gate.open()`.
    public func hold(_ key: String, until gate: Gate) { gates.withLock { $0[key] = gate } }
    public var requests: [URLRequest] { recorded.withLock { $0 } }

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        recorded.withLock { $0.append(request) }
        let path = request.url.map { String($0.path.drop(while: { $0 == "/" })) } ?? ""
        let key = "\(request.httpMethod ?? "GET") \(path)"
        if let gate = gates.withLock({ $0[key] }) { await gate.wait() }
        let queued: Reply? = sequences.withLock { all in
            guard var list = all[key], !list.isEmpty else { return nil }
            let first = list.count > 1 ? list.removeFirst() : list[0]
            all[key] = list
            return first
        }
        guard let reply = queued ?? replies.withLock({ $0[key] }) else { throw URLError(.cannotFindHost) }
        let url = request.url ?? URL(fileURLWithPath: "/")
        switch reply {
        case .json(let status, let body):
            return (Data(body.utf8), HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!)
        case .data(let status, let body):
            return (body, HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!)
        case .failure(let code):
            throw URLError(code)
        }
    }
}

/// Cổng chặn một key cho tới khi `open()` — test hai lời gọi chồng nhau.
public actor Gate {
    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []
    public init() {}
    func wait() async {
        if isOpen { return }
        await withCheckedContinuation { waiters.append($0) }
    }
    public func open() { isOpen = true; for waiter in waiters { waiter.resume() }; waiters = [] }
}
