import Foundation

/// Lỗi duy nhất đi ra khỏi tầng Data. Mọi hàm của repository / store là `async throws(AppError)`.
/// Text cho người dùng: `error.message` (Localization).
public enum AppError: Error, Equatable, Sendable {
    case noConnection                          // mất mạng hoặc timeout
    case notFound                              // HTTP 404, hoặc không có dữ liệu (kể cả cache)
    case server(status: Int, code: String?)    // HTTP không 2xx khác 404; code = "error.code" của body (api.md §7)
    case invalidData                           // JSON / dữ liệu server không đọc được
    case storage                               // SwiftData / Keychain lỗi
    case cancelled                             // Task bị huỷ (vd. rời màn khi đang tải) — UI bỏ qua, không hiện lỗi
    case unknown

    /// Dịch lỗi bất kỳ (URLSession, decode, SwiftData...) thành AppError. Chỉ tầng Data / Networking gọi.
    public init(_ error: any Error) {
        switch error {
        case let error as AppError: self = error
        case is CancellationError: self = .cancelled
        case let error as URLError:
            self = error.code == .cancelled ? .cancelled : .noConnection
        case is DecodingError: self = .invalidData
        default: self = .unknown
        }
    }

    public var isUnauthorized: Bool { if case .server(401, _) = self { true } else { false } }
}

/// Chạy `operation`, đổi mọi lỗi thành AppError. Dùng ở tầng Data quanh SwiftData / Keychain / decode:
/// `try await appErrorOf { try context.save() }`.
public func appErrorOf<T>(_ operation: () async throws -> T) async throws(AppError) -> T {
    do { return try await operation() } catch { throw AppError(error) }
}
