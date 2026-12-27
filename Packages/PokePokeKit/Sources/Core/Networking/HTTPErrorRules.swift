import Foundation

/// Quy tắc đọc / phản ứng với response của một API cụ thể. `HTTPClient` không biết định dạng body lỗi
/// hay mã lỗi nào: tầng app cung cấp. Mặc định: không có mã, không refresh, không làm gì thêm.
public struct HTTPErrorRules: Sendable {
    /// Mã lỗi đọc từ body của response không 2xx; đi ra ở `AppError.server(status:code:)`.
    public var code: @Sendable (_ body: Data) -> String?
    /// Mã đi cùng `401` nghĩa là access token hết hạn → `refresh` một lần rồi gửi lại. nil = không bao giờ refresh.
    public var tokenExpiredCode: String?
    /// Gọi với MỌI response không 2xx (kể cả của lần gửi lại), trước khi xử lý `401`.
    public var onError: @Sendable (_ response: HTTPRawResponse) async -> Void
    /// Gọi với MỌI response nhận được, để đọc header riêng của API.
    public var onResponse: @Sendable (_ response: HTTPURLResponse) async -> Void

    public init(
        code: @escaping @Sendable (_ body: Data) -> String? = { _ in nil },
        tokenExpiredCode: String? = nil,
        onError: @escaping @Sendable (_ response: HTTPRawResponse) async -> Void = { _ in },
        onResponse: @escaping @Sendable (_ response: HTTPURLResponse) async -> Void = { _ in }
    ) {
        self.code = code
        self.tokenExpiredCode = tokenExpiredCode
        self.onError = onError
        self.onResponse = onResponse
    }
}
