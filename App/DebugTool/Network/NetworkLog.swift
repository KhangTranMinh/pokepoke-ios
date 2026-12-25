import Foundation
import Observation

struct NetworkLogEntry: Identifiable, Equatable, Sendable {
    let id: UUID
    let startedAt: Date
    let method: String
    let url: String
    let requestHeaders: [String: String]  // Authorization đã che
    let requestBody: String?
    var status: Int? = nil  // nil = lỗi mạng
    var responseBody: String? = nil
    var errorDescription: String? = nil
    var durationMs: Int = 0
}

/// Log trong bộ nhớ, mới nhất đứng đầu, tối đa `capacity` dòng. Mất khi tắt app.
@MainActor @Observable
final class NetworkLog {
    static let capacity = 200
    private(set) var entries: [NetworkLogEntry] = []

    func add(_ entry: NetworkLogEntry) {
        entries.insert(entry, at: 0)
        if entries.count > Self.capacity { entries.removeLast(entries.count - Self.capacity) }
    }

    func clear() { entries.removeAll() }
}
