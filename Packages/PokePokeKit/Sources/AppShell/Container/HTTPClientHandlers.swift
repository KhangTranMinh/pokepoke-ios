import AppUpdateDomain
import Networking

/// Việc `HTTPClient` nhờ app làm khi server trả lỗi hoặc tín hiệu đặc biệt. `HTTPClient` phải có trước repository và store,
/// nên tạo với các hàm rỗng ở đây, dựng xong container mới gắn hàm thật.
struct HTTPClientHandlers: Sendable {
    /// 401: tham số là token vừa bị từ chối.
    let unauthorized = DeferredHandler<String, Void>(fallback: ())
    /// Token hết hạn: `live` gắn ngay khi có `AuthRepositoryImpl`.
    let refresh = DeferredHandler<String, TokenRefreshResult>(fallback: .loggedOut)
    /// 426: link cập nhật, nguyên chữ server gửi.
    let updateRequired = DeferredHandler<String?, Void>(fallback: ())
    /// 403 `feature_disabled`: khóa của cờ.
    let featureDisabled = DeferredHandler<String?, Void>(fallback: ())
    /// Header báo có tin in-app đang chờ.
    let inAppMessagePending = DeferredHandler<Void, Void>(fallback: ())

    @MainActor func connect(to container: AppContainer) {
        let session = container.session
        let update = container.update
        let flags = container.featureFlags
        let inAppMessage = container.inAppMessage
        unauthorized.set { await session.handleUnauthorized(token: $0) }
        // Link không phải `https` thì bỏ, app vẫn bị chặn.
        updateRequired.set { await update.requireUpdate(updateURL: UpdateURL.parse($0)) }
        featureDisabled.set { await flags.disable(key: $0) }
        inAppMessagePending.set { await inAppMessage.headerSeen() }
    }
}
