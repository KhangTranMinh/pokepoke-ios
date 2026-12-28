import Foundation

// Hợp đồng với app chính: docs/host-api.md, mục "Trang Flutter". Đổi ở đó trước.

/// App chính cài đặt: gọi API có token, header như mọi request của app.
public protocol CollectionHostApi: Sendable {
    /// path không có "/" đầu. Ném `CollectionNetworkError` khi không có mạng; mã HTTP lỗi vẫn trả về bình thường.
    /// Trang bị đóng thì `Task` đang gọi bị huỷ.
    func send(method: String, path: String, body: String?) async throws -> CollectionHostResponse
}

public struct CollectionHostResponse: Sendable, Equatable {
    public let status: Int
    public let body: String?

    public init(status: Int, body: String?) {
        self.status = status
        self.body = body
    }
}

public struct CollectionNetworkError: Error {
    public init() {}
}

public struct CollectionConfig: Sendable, Equatable {
    /// "en" | "vi"
    public var language: String
    public var darkTheme: Bool
    /// api.md §20
    public var themeId: String?
    public var startPath: String
    /// Vẽ nhãn công nghệ cho người test; app chính tắt ở prod.
    public var showBadge: Bool

    public init(
        language: String, darkTheme: Bool, themeId: String?, startPath: String = "collection",
        showBadge: Bool = false
    ) {
        self.language = language
        self.darkTheme = darkTheme
        self.themeId = themeId
        self.startPath = startPath
        self.showBadge = showBadge
    }
}
