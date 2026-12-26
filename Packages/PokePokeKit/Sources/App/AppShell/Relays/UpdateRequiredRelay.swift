import AppUpdateDomain
import Foundation
import Synchronization

/// Như `UnauthorizedRelay`: chuyển tiếp `426 update_required` từ HTTPClient sang `AppUpdateStore`.
final class UpdateRequiredRelay: Sendable {
    private let handler = Mutex<(@Sendable (String?) async -> Void)?>(nil)

    /// `updateUrl` là chữ server gửi: không phải `https` thì bỏ link, app vẫn bị chặn.
    func connect(to store: AppUpdateStore) {
        handler.withLock { $0 = { text in await store.requireUpdate(updateURL: UpdateURL.parse(text)) } }
    }

    func notify(_ updateURL: String?) async { await handler.withLock { $0 }?(updateURL) }
}
