import Storage
import Synchronization

/// Cặp token hiện tại trong bộ nhớ (nạp từ Keychain khi tạo). HTTPClient đọc access token mỗi request.
public final class TokenStore: Sendable {
    private let value: Mutex<(access: String, refresh: String)?>
    public init(secure: any SecureStore) {
        let access = (try? secure.string(AuthRepositoryImpl.Key.accessToken)) ?? nil
        let refresh = (try? secure.string(AuthRepositoryImpl.Key.refreshToken)) ?? nil
        if let access, let refresh { value = Mutex((access, refresh)) } else { value = Mutex(nil) }
    }
    public var current: String? { value.withLock { $0?.access } }
    var refreshToken: String? { value.withLock { $0?.refresh } }
    func set(access: String, refresh: String) { value.withLock { $0 = (access, refresh) } }
    func clear() { value.withLock { $0 = nil } }
}
