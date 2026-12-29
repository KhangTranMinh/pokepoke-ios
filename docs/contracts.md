# Contracts — kiểu và protocol Swift

> Code đánh dấu **(đã chạy thử)** đã compile + test xanh trên Xcode 27.3 (Swift 6.4, strict concurrency) trong project nháp, cùng `make check` (47 test package + 14 test app). **Copy nguyên văn** vào đúng đường dẫn (`Packages/PokePokeKit/Sources/<Nhóm>/<Target>/<File>`), đừng "cải tiến". Phần **đặc tả** (bảng, chữ ký) viết theo đúng tên / chữ ký ghi ở đây. Luật tầng: [plan.md](plan.md) §3.
>
> **Đường dẫn từ I31a:** mỗi file một kiểu chính, `Domain` / `AppData` chia thư mục theo tính năng (CLAUDE.md, "Cấu trúc thư mục"). Khối code dài cũ gộp nhiều kiểu: tên file thật ghi ở tiêu đề / ghi chú của từng mục; **đừng gộp lại khi chép**.

> **Đường dẫn từ I31b:** target nằm trong thư mục nhóm `Sources/<Core|Common|Business|Features|App>/<Target>/` (`TestSupport` đứng riêng), test cùng nhóm. `AppSettings`, `UsageSessionID` → `AppState`; `AppConfig`, `ClientHeaders`, `UpdateURL` → `AppCommon`; `AppScreen`, `AppFeature` → `Domain`. `HTTPClient` không còn `onUpdateRequired` / `onFeatureDisabled` và không tự đọc body lỗi: nhận `errorRules: HTTPErrorRules` (bắt buộc; app dùng `.backend(onUpdateRequired:onFeatureDisabled:)`), đường dẫn `v1/heartbeat` thay bằng `HTTPRequest(reportsUnauthorized: false)`. Khối code `HTTPClient` / `AppContainer` bên dưới là bản trước I31b.

> **Đường dẫn từ I31c** (thay ghi chú I31b ở trên khi khác): nhóm `Common` không còn — `DesignSystem`, `Localization`, `Navigation` đứng thẳng dưới `Sources/`; `AppState` → `SharedState` (`Business/`); `Core` tách thành `Types` (lỗi, đồng hồ, phiên bản) và `Storage` (`KeyValueStore`, `SecureStore`); `AppCommon` không còn: `ClientHeaders`, `HTTPErrorRules.backend`, `UpdateURL` → `AppData/Shared/Backend/`, `AppConfig` → `AppShell/Config/`; model / repository quiz và chatbot → `Features/Feature{Quiz,Chatbot}/{Domain,Data}`; `FeatureStore` → `FeaturePayment`. Cây đầy đủ: plan.md §4.1.
>
> **Đường dẫn từ I31e** (thay mọi ghi chú trên khi khác): `Business` chỉ còn Pokémon (`Domain/Pokemon`, `AppData/Pokemon`). Quy ước server ở module `ServerRules` (`ClientHeaders`, `HTTPErrorRules.server` thay cho `.backend`; `onUpdateRequired` nhận `updateUrl` dạng chữ), `UpdateURL` ở `AppUpdateDomain`. Model / protocol / store của feature nào nằm ở `Features/Feature<X>/Domain/{Model,Repository,State}`, DTO / cache / cài đặt ở `Features/Feature<X>/Data/{Remote,Local,Repository}` (`Events` → `FeatureAnalytics`, `FeatureFlags` → `FeatureFlag`, `Store` → `FeaturePayment`); không còn `SharedState`. `AppScreen` đổi tên `ScreenName` (`AnalyticsDomain`), `AppFeature` ở `FlagDomain`. `AppDatabase` tách thành `PokemonDatabase`, `FavouriteDatabase`, `AnalyticsDatabase` (mỗi cái một file). Khối code cũ không viết lại.
>
> **Đường dẫn từ I43** (thay mọi ghi chú trên khi khác): `Business/Pokemon/{Domain,Data}`; module `Domain` → `PokemonDomain`, `AppData` → `PokemonData`; test ở `Tests/Business/Pokemon/Data`.
>
> **`AppShell` từ I31f:** `AppContainer` chỉ dựng và giữ object; vòng đời app ở `AppLifecycle` (`container.lifecycle`), URL / notification ở `LinkOpener` (`container.links`, thay `AppContainer.open` / `openNotification` trong khối code cũ); repository truyền vào `init` gộp trong struct `Repositories`.

## 0. Ba mẫu cần nhớ

```swift
// 1) Gọi hàm typed throws trong ViewModel / store — luôn ghi rõ `do throws(AppError)` (Swift 6 chưa tự suy ra):
do throws(AppError) {
    items = try await repository.page(offset: 0).items
} catch .cancelled {
    // rời màn khi đang tải: bỏ qua
} catch {
    self.error = error            // error: AppError
}

// 2) Ở tầng Data, đổi lỗi hệ thống thành AppError:
let data = try await appErrorOf { try JSONCoding.encoder.encode(body) }       // throws(AppError)
do { try await cache.save(...) } catch { log.error("save: \(error)") }        // ghi cache lỗi: chỉ log

// 3) Bắt theo từng loại lỗi (offline-first):
do throws(AppError) { ... } catch .noConnection { /* đọc cache */ } catch .server(status: 400, code: "invalid_parameter") { ... }
```

## 1. `Core`

### 1.1. `Core/AppError.swift` (đã chạy thử)

```swift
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
```

### 1.2. `AppState/AppSettings.swift` (đã chạy thử)

Cài đặt nhỏ quan sát được (RootView đọc `onboardingCompleted` để hiện / đóng Onboarding).

```swift
import Foundation
import Observation

/// Cài đặt cục bộ nhỏ (UserDefaults), quan sát được từ SwiftUI. Khóa: plan.md §7.
/// Test: `AppSettings(store: InMemoryKeyValueStore())`.
@MainActor @Observable
public final class AppSettings {
    @ObservationIgnored private let store: any KeyValueStore

    public var onboardingCompleted: Bool {
        didSet { store.set(onboardingCompleted ? "true" : nil, Keys.onboardingCompleted) }
    }
    public var notificationPermissionAsked: Bool {
        didSet { store.set(notificationPermissionAsked ? "true" : nil, Keys.notificationPermissionAsked) }
    }

    public init(store: any KeyValueStore) {
        self.store = store
        onboardingCompleted = store.string(Keys.onboardingCompleted) == "true"
        notificationPermissionAsked = store.string(Keys.notificationPermissionAsked) == "true"
    }

    public enum Keys {
        public static let onboardingCompleted = "onboarding.completed"
        public static let notificationPermissionAsked = "notification.permission_asked"
        public static let installed = "app.installed"
    }
}
```

### 1.3. `Core/Stores.swift` (đã chạy thử)

> **I18: đã tách thành** `Core/KeyValueStore.swift` (`KeyValueStore`, `UserDefaultsStore`), `Core/SecureStore.swift` (`SecureStore`, `KeychainError`, `KeychainStore`), `Core/AppClock.swift`. `InMemoryKeyValueStore` và `InMemorySecureStore` chuyển sang `TestSupport/InMemoryStores.swift` (code bên dưới giữ nguyên, chỉ đổi chỗ).

`KeyValueStore` (UserDefaults, chuỗi), `SecureStore` (Keychain). Bản `InMemory*` cho test.

```swift
import Foundation
import Security
import Synchronization

// MARK: - Key-value (UserDefaults). Chỉ lưu chuỗi: Bool → "true"/"false", số → String(n).

public protocol KeyValueStore: Sendable {
    func string(_ key: String) -> String?
    func set(_ value: String?, _ key: String)     // nil = xóa
}

public struct UserDefaultsStore: KeyValueStore {
    // UserDefaults an toàn đa luồng nhưng không khai báo Sendable → giữ suite name, lấy lại mỗi lần.
    private let suiteName: String?
    public init(suiteName: String? = nil) { self.suiteName = suiteName }
    private var defaults: UserDefaults { suiteName.flatMap(UserDefaults.init(suiteName:)) ?? .standard }
    public func string(_ key: String) -> String? { defaults.string(forKey: key) }
    public func set(_ value: String?, _ key: String) {
        if let value { defaults.set(value, forKey: key) } else { defaults.removeObject(forKey: key) }
    }
}

public final class InMemoryKeyValueStore: KeyValueStore {
    private let storage: Mutex<[String: String]>
    public init(_ initial: [String: String] = [:]) { storage = Mutex(initial) }
    public func string(_ key: String) -> String? { storage.withLock { $0[key] } }
    public func set(_ value: String?, _ key: String) { storage.withLock { $0[key] = value } }
}

// MARK: - Secure store (Keychain). Lỗi được throw → tầng Data đổi thành AppError.storage.

public protocol SecureStore: Sendable {
    func string(_ key: String) throws -> String?
    func set(_ value: String?, _ key: String) throws   // nil = xóa
    func removeAll() throws
}

public struct KeychainError: Error, Equatable, Sendable { public let status: OSStatus }

/// Generic password, một `service` cho mỗi nhóm khóa (vd. "<bundleId>.auth").
public struct KeychainStore: SecureStore {
    public let service: String
    public init(service: String) { self.service = service }

    private func query(_ key: String? = nil) -> [String: Any] {
        var q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service]
        if let key { q[kSecAttrAccount as String] = key }
        return q
    }

    public func string(_ key: String) throws -> String? {
        var q = query(key)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = item as? Data else { throw KeychainError(status: status) }
        return String(decoding: data, as: UTF8.self)
    }

    public func set(_ value: String?, _ key: String) throws {
        let deleteStatus = SecItemDelete(query(key) as CFDictionary)
        guard deleteStatus == errSecSuccess || deleteStatus == errSecItemNotFound else {
            throw KeychainError(status: deleteStatus)
        }
        guard let value else { return }
        var add = query(key)
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(add as CFDictionary, nil)
        guard status == errSecSuccess else { throw KeychainError(status: status) }
    }

    public func removeAll() throws {
        let status = SecItemDelete(query() as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw KeychainError(status: status) }
    }
}

public final class InMemorySecureStore: SecureStore {
    private let storage = Mutex<[String: String]>([:])
    /// Khác nil → mọi hàm throw lỗi này (test nhánh lỗi).
    private let failure = Mutex<KeychainError?>(nil)
    public init() {}
    public func fail(with error: KeychainError?) { failure.withLock { $0 = error } }
    private func check() throws { if let e = failure.withLock({ $0 }) { throw e } }
    public func string(_ key: String) throws -> String? { try check(); return storage.withLock { $0[key] } }
    public func set(_ value: String?, _ key: String) throws { try check(); storage.withLock { $0[key] = value } }
    public func removeAll() throws { try check(); storage.withLock { $0.removeAll() } }
}

```

### 1.4. `AppCommon/AppConfig.swift` (đã chạy thử, I01)

```swift
import Foundation

/// Giá trị theo môi trường, đọc từ Info.plist (giá trị gốc ở configs/*.xcconfig).
public struct AppConfig: Sendable, Equatable {
    public let envName: String            // "dev" | "qa" | "prod"
    public let baseURL: URL               // có "/" cuối
    public let deeplinkScheme: String
    public let googleIOSClientID: String?     // nil khi chưa cấu hình (trước I10)
    public let googleServerClientID: String
    public let appVersion: String         // CFBundleShortVersionString
    public let buildNumber: Int           // CFBundleVersion

    public init(envName: String, baseURL: URL, deeplinkScheme: String, googleIOSClientID: String?,
                googleServerClientID: String, appVersion: String, buildNumber: Int) {
        self.envName = envName
        self.baseURL = baseURL
        self.deeplinkScheme = deeplinkScheme
        self.googleIOSClientID = googleIOSClientID
        self.googleServerClientID = googleServerClientID
        self.appVersion = appVersion
        self.buildNumber = buildNumber
    }

    /// Thiếu key bắt buộc = lỗi cấu hình build → dừng app ngay (preconditionFailure), không đoán giá trị.
    public static func fromInfoPlist(_ bundle: Bundle = .main) -> AppConfig {
        func optional(_ key: String) -> String? {
            guard let value = bundle.object(forInfoDictionaryKey: key) as? String, !value.isEmpty else { return nil }
            return value
        }
        func required(_ key: String) -> String {
            guard let value = optional(key) else { preconditionFailure("Info.plist thiếu \(key)") }
            return value
        }
        guard let url = URL(string: required("BASE_URL")) else { preconditionFailure("BASE_URL sai") }
        return AppConfig(
            envName: required("ENV_NAME"),
            baseURL: url,
            deeplinkScheme: required("DEEPLINK_SCHEME"),
            googleIOSClientID: optional("GOOGLE_IOS_CLIENT_ID"),
            googleServerClientID: required("GOOGLE_SERVER_CLIENT_ID"),
            appVersion: required("CFBundleShortVersionString"),
            buildNumber: Int(required("CFBundleVersion")) ?? 0
        )
    }
}
```

## 2. `Localization`

### 2.1. `Localization/L10n.swift` (đã chạy thử)

```swift
import Core
import Foundation

/// Tra chuỗi trong `Localizable.xcstrings` của target này.
/// Ngôn ngữ = ngôn ngữ app đang chạy: theo máy, hoặc người dùng chọn riêng cho app ở Settings của iOS
/// (đổi xong iOS khởi động lại app → không cần cập nhật trực tiếp). Không có đổi ngôn ngữ trong app.
public enum L10n {
    /// "en" | "vi".
    public static var language: String { normalized(Bundle.module.preferredLocalizations.first) }

    /// `L10n.string("home_search_not_found", query)` — tham số theo `%@`, `%ld`, `%.1f` trong chuỗi.
    public static func string(_ key: String, _ args: any CVarArg...) -> String {
        string(key, language: language, args)
    }

    /// Cho test / preview cần ngôn ngữ cố định.
    public static func string(_ key: String, language: String, _ args: [any CVarArg] = []) -> String {
        let bundle = Bundle.module.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .module
        let format = bundle.localizedString(forKey: key, value: nil, table: nil)
        return args.isEmpty ? format : String(format: format, locale: Locale(identifier: language), arguments: args)
    }

    static func normalized(_ code: String?) -> String { code?.hasPrefix("vi") == true ? "vi" : "en" }
}

/// Text cho lỗi (giống app Android). Không bao giờ hiện `error.message` của server.
extension AppError {
    /// "error.code" của server có text riêng: `error_<code>_title` / `error_<code>_message`.
    static let knownServerCodes: Set<String> = [
        "rate_limited", "upstream_unavailable", "not_ready", "internal_error", "unauthorized",
        "favourite_limit_reached", "invalid_google_token", "account_conflict",
    ]

    public var title: String { title(language: L10n.language) }
    public var message: String { message(language: L10n.language) }

    public func title(language: String) -> String {
        switch self {
        case .noConnection: L10n.string("ui_error_no_connection_title", language: language)
        case .notFound: L10n.string("ui_error_not_found_title", language: language)
        case .server(_, let code?) where Self.knownServerCodes.contains(code):
            L10n.string("error_\(code)_title", language: language)
        case .server: L10n.string("ui_error_server_title", language: language)
        case .invalidData, .storage, .cancelled, .unknown: L10n.string("ui_error_unknown_title", language: language)
        }
    }

    public func message(language: String) -> String {
        switch self {
        case .noConnection: L10n.string("ui_error_no_connection_message", language: language)
        case .notFound: L10n.string("ui_error_not_found_message", language: language)
        case .server(_, let code?) where Self.knownServerCodes.contains(code):
            L10n.string("error_\(code)_message", language: language)
        case .server(let status, _): L10n.string("ui_error_server_message", language: language, [status])
        case .invalidData, .storage, .cancelled, .unknown: L10n.string("ui_error_unknown_message", language: language)
        }
    }
}
```

### 2.2. Dùng trong View

```swift
Text(L10n.string("home_tab"))                                  // chuỗi tĩnh
Text(L10n.string("home_search_not_found", query))               // có tham số
Button(L10n.string("ui_retry")) { ... }
.navigationTitle(L10n.string("favourite_title"))
.accessibilityLabel(L10n.string("auth_close"))
Text(error.message)                                             // AppError
Text(verbatim: pokemon.name)                                    // dữ liệu, không dịch
Text(date.formatted(.dateTime.day().month().year().hour().minute().locale(Locale(identifier: L10n.language))))
```

Key riêng iOS (đã có trong `docs/resources/Localizable.xcstrings`): `designsystem_ok`, `home_select_pokemon` (cột phải iPad khi chưa chọn), `me_language_footer`, `me_language_open_settings`, `details_value_none`. Đã bỏ: `me_language_system`, `me_language_error` (không đổi ngôn ngữ trong app).

## 3. `DesignSystem`

Phong cách: tông đỏ san hô ấm + navy, bo góc mềm, light / dark. Không dùng logo / font / hình Pokémon chính thức. Ưu tiên view chuẩn của SwiftUI (`ContentUnavailableView`, `ProgressView`, `.alert`, `.buttonStyle(.borderedProminent)`, `List`, `.swipeActions`) — chỉ viết component khi dùng ở ≥ 2 màn. Nút nổi bật dùng `.pokeProminentButton()` (= `.borderedProminent` + chữ `PokeColor.onPrimary`, đủ tương phản ở dark) thay vì `.buttonStyle(.borderedProminent)` trực tiếp.

### 3.1. Đã chạy thử (copy nguyên văn)

```swift
import Core
import Localization
import SwiftUI

public extension View {
    /// Alert cho lỗi một lần (vd. làm mới thất bại, thêm favourite thất bại). Đóng → `error = nil`.
    /// `.cancelled` không bao giờ được gán vào đây (ViewModel bỏ qua).
    func errorAlert(_ error: Binding<AppError?>) -> some View {
        alert(
            error.wrappedValue?.title ?? "",
            isPresented: Binding(get: { error.wrappedValue != nil }, set: { if !$0 { error.wrappedValue = nil } }),
            presenting: error.wrappedValue
        ) { _ in
            Button(L10n.string("designsystem_ok"), role: .cancel) {}
        } message: { error in
            Text(error.message)
        }
    }
}
```

```swift
import Core
import Localization
import SwiftUI

/// Cuối lưới: đang tải trang sau / lỗi + Retry.
public struct LoadMoreFooter: View {
    let isLoading: Bool
    let error: AppError?
    let retry: () -> Void

    public init(isLoading: Bool, error: AppError?, retry: @escaping () -> Void) {
        self.isLoading = isLoading
        self.error = error
        self.retry = retry
    }

    public var body: some View {
        if isLoading {
            ProgressView().padding()
        } else if error != nil {
            VStack(spacing: 8) {
                Text(L10n.string("ui_load_more_error")).foregroundStyle(.secondary)
                Button(L10n.string("ui_retry"), action: retry)
            }
            .padding()
        }
    }
}

/// Lỗi chiếm cả màn, có nút Retry.
public struct ErrorView: View {
    let error: AppError
    let retry: () -> Void

    public init(error: AppError, retry: @escaping () -> Void) {
        self.error = error
        self.retry = retry
    }

    public var body: some View {
        ContentUnavailableView {
            Label(error.title, systemImage: "exclamationmark.triangle")
        } description: {
            Text(error.message)
        } actions: {
            Button(L10n.string("ui_retry"), action: retry).buttonStyle(.borderedProminent)
        }
    }
}

#Preview("Error") { ErrorView(error: .noConnection) {} }
```

```swift
import Localization
import SwiftUI

/// Dải báo đang hiện dữ liệu cache vì mất mạng.
public struct OfflineBanner: View {
    public init() {}
    public var body: some View {
        Label(L10n.string("ui_offline_banner"), systemImage: "wifi.slash")
            .font(.footnote)
            .frame(maxWidth: .infinity)
            .padding(8)
            .background(.yellow.opacity(0.25), in: RoundedRectangle(cornerRadius: 8))
            .accessibilityIdentifier("offline_banner")
    }
}

#Preview { OfflineBanner().padding() }
```

```swift
import SwiftUI

/// Thẻ Pokémon trong lưới (Home, Favourite, kết quả tìm). Ảnh tải bằng AsyncImage (URLCache giữ ảnh).
public struct PokemonCard: View {
    let title: String
    let overline: String
    let imageURL: URL

    public init(title: String, overline: String, imageURL: URL) {
        self.title = title
        self.overline = overline
        self.imageURL = imageURL
    }

    public var body: some View {
        VStack(spacing: 4) {
            AsyncImage(url: imageURL) { image in
                image.resizable().scaledToFit()
            } placeholder: {
                ProgressView()
            }
            .frame(height: 96)
            Text(overline).font(.caption).foregroundStyle(.secondary)
            Text(title).font(.headline).lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 16))
        .contentShape(RoundedRectangle(cornerRadius: 16))
    }
}

/// Lưới tự đổi số cột theo bề rộng (iPhone 2–3 cột, iPad nhiều hơn).
public let pokemonGridColumns = [GridItem(.adaptive(minimum: 150), spacing: 12)]

#Preview {
    PokemonCard(title: "Pikachu", overline: "#0025",
                imageURL: URL(string: "https://dev.pokepoke-khang.duckdns.org/images/thumb/25.png") ?? URL(fileURLWithPath: "/"))
        .frame(width: 170)
        .padding()
}
```

### 3.2. Màu — `DesignSystem/Theme/PokeColor.swift` (đặc tả, I03)

`public enum PokeColor` với `static let <role>: Color`, mỗi màu tạo bằng `Color(UIColor { $0.userInterfaceStyle == .dark ? dark : light })` từ hex (viết helper `UIColor(hex: 0xBE1E37)`). **Bắt buộc:** hàm tạo màu động là `nonisolated` và closure ghi `@Sendable` (`private nonisolated static func adaptive(light:dark:)`, `UIColor { @Sendable trait in … }`) — DesignSystem có default isolation MainActor, closure mặc định thành `@MainActor` nhưng UIKit gọi nó ở render thread → crash `_dispatch_assert_queue_fail` (đã gặp ở I06a):

| Role | Light | Dark |
|---|---|---|
| primary | `#BE1E37` | `#FF8A80` |
| primaryContainer | `#FFDADC` | `#7F1420` |
| secondary | `#3D5A80` | `#A9C7F0` |
| tertiaryContainer | `#FFDEA6` | `#5C4200` |
| surfaceContainer | `#FCEAE5` | `#271D1B` |

- App: `.tint(PokeColor.primary)` trên `TabView` của `RootView` (mọi nút / link / toggle lấy màu này). Nền màn để mặc định của hệ thống (`List`, `Form` tự đúng light / dark).
- `PokemonCard` dùng `.background(.background.secondary)` — giữ nguyên. `OfflineBanner` có thể đổi sang `PokeColor.tertiaryContainer`.
- Màu type Pokémon (chỉ Details, đặt ở `FeatureDetails/TypeColors.swift` vì cần `PokemonType` của Domain), cùng màu light / dark: normal `#A8A77A`, fire `#EE8130`, water `#6390F0`, electric `#F7D02C`, grass `#7AC74C`, ice `#96D9D6`, fighting `#C22E28`, poison `#A33EA1`, ground `#E2BF65`, flying `#A98FF3`, psychic `#F95587`, bug `#A6B91A`, rock `#B6A136`, ghost `#735797`, dragon `#6F35FC`, dark `#705746`, steel `#B7B7CE`, fairy `#D685AD`, unknown `#68A090`. Chữ trên chip: trắng nếu `0.299R + 0.587G + 0.114B < 0.5` (R, G, B ∈ [0,1]), ngược lại đen — helper `PokeColor.prefersWhiteText(hex: UInt32) -> Bool` ở DesignSystem (có test: `0xF7D02C` → đen, `0x6F35FC` → trắng).

### 3.3. Component còn lại (đặc tả, I03)

| Component | Chữ ký | Hành vi |
|---|---|---|
| `TypeChip` | `(_ text: String, background: Color, foreground: Color)` | capsule, padding ngang 12 dọc 4, `.caption.bold()` |
| `PokeballIcon` | `(size: CGFloat)` | không có SF Symbol: `Circle().stroke(lineWidth: size*0.08)` + thanh ngang cao `size*0.08` qua tâm + `Circle` nhỏ đường kính `size*0.3` ở giữa (nền `.background`, viền cùng màu); màu `.foregroundStyle(.tint)`. Thay `Image(systemName: "circle.circle")` ở Onboarding / Login / placeholder |
| `RemoteImage` | `(url: URL?, size: CGFloat)` | `AsyncImage`; đang tải → `ProgressView`; lỗi / nil → `PokeballIcon` màu `.secondary`; xong → `.resizable().scaledToFit()` không nền. `PokemonCard` đổi sang dùng nó |
| `pokemonGridColumns` | (đã có) | lưới Home / Favourite / kết quả tìm |

Test DesignSystem: hex → màu, `prefersWhiteText`. Không snapshot test.

## 4. `Networking`

### 4.1. `Networking/HTTPClient.swift` (đã chạy thử; I17 thêm refresh — §11)

> **I18: đã tách thành** `HTTPTransport.swift` (`HTTPTransport`, `URLSessionTransport`), `HTTPRequest.swift` (`HTTPMethod`, `HTTPRequest`), `TokenRefreshResult.swift`, `HTTPClient.swift`, `JSONCoding.swift`, `ClientHeaders.swift`.

```swift
import Core
import Foundation

/// Lớp gửi request thật. Bản thật bọc URLSession; test dùng FakeTransport (TestSupport).
public protocol HTTPTransport: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

public struct URLSessionTransport: HTTPTransport {
    private let session: URLSession
    public init(session: URLSession = .shared) { self.session = session }
    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (data, http)
    }
}

public enum HTTPMethod: String, Sendable { case get = "GET", post = "POST", put = "PUT", patch = "PATCH", delete = "DELETE" }

public struct HTTPRequest: Sendable, Equatable {
    public var method: HTTPMethod
    public var path: String                // không có "/" đầu, vd. "v1/pokemon"
    public var query: [URLQueryItem]
    public var body: Data?                 // JSON đã encode
    public var sendsToken: Bool            // false cho POST v1/auth/google
    public init(_ method: HTTPMethod, _ path: String, query: [URLQueryItem] = [], body: Data? = nil, sendsToken: Bool = true) {
        self.method = method
        self.path = path
        self.query = query
        self.body = body
        self.sendsToken = sendsToken
    }
}

public final class HTTPClient: Sendable {
    private let baseURL: URL
    private let transport: any HTTPTransport
    private let headers: @Sendable () -> [String: String]
    private let token: @Sendable () async -> String?
    private let onUnauthorized: @Sendable (_ token: String) async -> Void

    /// - headers: header chung, đọc MỖI request (Accept-Language đổi theo ngôn ngữ app) — `ClientHeaders.make`.
    /// - token: session token hiện tại (nil = chưa đăng nhập).
    /// - onUnauthorized: gọi khi request CÓ token nhận 401 (trừ path "v1/heartbeat"); AppShell xóa session cục bộ.
    public init(baseURL: URL, transport: any HTTPTransport,
                headers: @escaping @Sendable () -> [String: String],
                token: @escaping @Sendable () async -> String?,
                onUnauthorized: @escaping @Sendable (_ token: String) async -> Void) {
        self.baseURL = baseURL
        self.transport = transport
        self.headers = headers
        self.token = token
        self.onUnauthorized = onUnauthorized
    }

    /// Trả body khi 2xx. Lỗi đã dịch sẵn (plan.md §6): 404 → `.notFound`; HTTP khác → `.server(status, code)`;
    /// mạng / timeout → `.noConnection`; huỷ → `.cancelled`.
    @discardableResult
    public func send(_ request: HTTPRequest) async throws(AppError) -> Data {
        var components = URLComponents(url: baseURL.appendingPathComponent(request.path), resolvingAgainstBaseURL: false)
        if !request.query.isEmpty { components?.queryItems = request.query }
        guard let url = components?.url else { throw .unknown }
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = request.method.rawValue
        urlRequest.timeoutInterval = 20
        for (name, value) in headers() { urlRequest.setValue(value, forHTTPHeaderField: name) }
        urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
        var sentToken: String?
        if request.sendsToken, let token = await token() {
            urlRequest.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            sentToken = token
        }
        if let body = request.body {
            urlRequest.httpBody = body
            urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await appErrorOf { try await transport.send(urlRequest) }
        guard (200..<300).contains(response.statusCode) else {
            if response.statusCode == 401, let sentToken, !request.path.hasSuffix("v1/heartbeat") {
                await onUnauthorized(sentToken)
            }
            if response.statusCode == 404 { throw .notFound }
            throw .server(status: response.statusCode, code: Self.errorCode(in: data))
        }
        return data
    }

    /// Gửi rồi decode JSON bằng `JSONCoding.decoder`; JSON sai → `.invalidData`.
    public func send<T: Decodable>(_ request: HTTPRequest, as type: T.Type) async throws(AppError) -> T {
        let data = try await send(request)
        return try await appErrorOf { try JSONCoding.decoder.decode(T.self, from: data) }
    }

    private struct ErrorBody: Decodable {
        struct Inner: Decodable { let code: String? }
        let error: Inner?
    }

    static func errorCode(in data: Data) -> String? {
        (try? JSONCoding.decoder.decode(ErrorBody.self, from: data))?.error?.code
    }
}

public enum JSONCoding {
    /// Ngày ISO-8601 có hoặc không có phần thập phân giây.
    public static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            if let date = try? Date(text, strategy: .iso8601) { return date }
            if let date = try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Ngày không phải ISO-8601: \(text)")
        }
        return decoder
    }()

    public static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()
}

public enum ClientHeaders {
    /// Accept-Language + X-Device-Name (api.md đầu file). `language`: "en" | "vi".
    public static func make(language: String, deviceName: String) -> [String: String] {
        ["Accept-Language": language, "X-Device-Name": deviceName]
    }

    /// Simulator: "<SIMULATOR_DEVICE_NAME> (Simulator)"; máy thật: `model` (vd. "iPhone").
    /// Chỉ ASCII in được (0x20–0x7E), cắt 64 ký tự, rỗng → "iPhone".
    public static func deviceName(environment: [String: String] = ProcessInfo.processInfo.environment, model: String) -> String {
        let raw = environment["SIMULATOR_DEVICE_NAME"].map { "\($0) (Simulator)" } ?? model
        let ascii = String(raw.unicodeScalars.filter { (0x20...0x7E).contains($0.value) }.map(Character.init))
        let trimmed = String(ascii.trimmingCharacters(in: .whitespaces).prefix(64)).trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "iPhone" : trimmed
    }
}
```

## 5. `Domain` (§5.1–§5.3) và `AppState` (§5.4–§5.6)

`Domain` là Swift thuần, không biết luồng UI: model là `struct` `Sendable` **không `Codable`**, protocol repository trả `throws(AppError)`. Store `@MainActor @Observable` dùng chung toàn app (trạng thái đăng nhập, favourite, heartbeat) nằm ở target riêng **`AppState`** (phụ thuộc Core + Domain); Feature và `AppShell` import `AppState` khi cần store.

### 5.1. Model Pokémon — `Domain/Pokemon/` (đã chạy thử)

> **I31a:** mỗi kiểu một file cùng tên trong `Domain/Pokemon/` (`StatType` nằm cạnh `PokemonStat`, `EvolutionTrigger` cạnh `EvolutionCondition`, `pokemonPageSize` ở `PokemonPage.swift`, `pokemonSearchLimit` ở `SearchOutcome.swift`); `Snapshot` ở `Domain/Shared/`.

```swift
import Foundation

/// Model Domain KHÔNG Codable: cách lưu là việc của AppData (PokemonSummaryRecord, PokemonDetailRecord).
/// thumbnailURL: list / grid / favourite / cây tiến hóa; imageURL: header Details. URL tuyệt đối do backend trả.
public struct PokemonSummary: Equatable, Hashable, Sendable {
    public let id: Int
    public let name: String          // key API, vd. "mr-mime"; hiển thị qua PokemonFormat.displayName
    public let imageURL: URL
    public let thumbnailURL: URL
    public init(id: Int, name: String, imageURL: URL, thumbnailURL: URL) {
        self.id = id; self.name = name; self.imageURL = imageURL; self.thumbnailURL = thumbnailURL
    }
}

public struct PokemonDetail: Equatable, Sendable {
    public let summary: PokemonSummary
    public let heightDecimeters: Int
    public let weightHectograms: Int
    public let baseExperience: Int?
    public let types: [PokemonType]          // theo thứ tự server
    public let abilities: [PokemonAbility]
    public let stats: [PokemonStat]
    public let evolutionChain: EvolutionStage   // gốc của chuỗi
    public init(summary: PokemonSummary, heightDecimeters: Int, weightHectograms: Int, baseExperience: Int?,
                types: [PokemonType], abilities: [PokemonAbility], stats: [PokemonStat], evolutionChain: EvolutionStage) {
        self.summary = summary; self.heightDecimeters = heightDecimeters; self.weightHectograms = weightHectograms
        self.baseExperience = baseExperience; self.types = types; self.abilities = abilities; self.stats = stats
        self.evolutionChain = evolutionChain
    }
}

public struct PokemonAbility: Equatable, Sendable {
    public let name: String      // key API, vd. "overgrow"
    public let isHidden: Bool
    public init(name: String, isHidden: Bool) { self.name = name; self.isHidden = isHidden }
}

public struct PokemonStat: Equatable, Sendable {
    public let type: StatType
    public let baseValue: Int
    public init(type: StatType, baseValue: Int) { self.type = type; self.baseValue = baseValue }
}

public struct EvolutionStage: Equatable, Sendable {
    public let pokemon: PokemonSummary
    public let condition: EvolutionCondition?   // nil ở gốc
    public let evolvesTo: [EvolutionStage]
    public init(pokemon: PokemonSummary, condition: EvolutionCondition?, evolvesTo: [EvolutionStage]) {
        self.pokemon = pokemon; self.condition = condition; self.evolvesTo = evolvesTo
    }
}

public struct EvolutionCondition: Equatable, Sendable {
    public let trigger: EvolutionTrigger
    public let minLevel: Int?
    public let item: String?     // key API, vd. "thunder-stone"
    public init(trigger: EvolutionTrigger, minLevel: Int?, item: String?) {
        self.trigger = trigger; self.minLevel = minLevel; self.item = item
    }
}

public enum EvolutionTrigger: String, Equatable, Sendable {
    case levelUp = "level-up", useItem = "use-item", trade = "trade", other
    public init(key: String) { self = EvolutionTrigger(rawValue: key) ?? .other }
}

public enum PokemonType: String, Equatable, Sendable, CaseIterable {
    case normal, fire, water, electric, grass, ice, fighting, poison, ground, flying, psychic, bug, rock, ghost,
         dragon, dark, steel, fairy, unknown
    public init(key: String) { self = PokemonType(rawValue: key) ?? .unknown }
}

public enum StatType: String, Equatable, Sendable, CaseIterable {
    case hp, attack, defense, specialAttack = "special-attack", specialDefense = "special-defense", speed, unknown
    public init(key: String) { self = StatType(rawValue: key) ?? .unknown }
}

/// Định dạng dữ liệu (không phải text UI, không dịch).
public enum PokemonFormat {
    /// 25 → "#0025", 10001 → "#10001".
    public static func displayId(_ id: Int) -> String {
        let digits = String(id)
        return "#" + String(repeating: "0", count: max(0, 4 - digits.count)) + digits
    }
    /// "mr-mime" → "Mr Mime", "pikachu" → "Pikachu".
    public static func displayName(_ apiName: String) -> String {
        apiName.split(separator: "-").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }
}

/// Dữ liệu + cờ "đang hiện cache vì mất mạng".
public struct Snapshot<Value: Sendable>: Sendable {
    public let value: Value
    public let isOffline: Bool
    public init(_ value: Value, isOffline: Bool) { self.value = value; self.isOffline = isOffline }
}
extension Snapshot: Equatable where Value: Equatable {}

public let pokemonPageSize = 20
public let pokemonSearchLimit = 20   // backend cho 1..50

/// Một trang của list (vị trí offset ..< offset + items.count).
public struct PokemonPage: Equatable, Sendable {
    public let items: [PokemonSummary]
    public let isOffline: Bool           // trang lấy từ cache vì mất mạng
    public let endReached: Bool          // không còn trang sau
    public init(items: [PokemonSummary], isOffline: Bool, endReached: Bool) {
        self.items = items; self.isOffline = isOffline; self.endReached = endReached
    }
}

public enum SearchOutcome: Equatable, Sendable {
    case found([PokemonSummary], isOffline: Bool)   // không rỗng, theo thứ tự server xếp hạng
    case notFound
}
```

### 5.2. Model tài khoản (đã chạy thử)

> **I31a:** `Domain/Auth/` (`Session`, `DeviceSession`), `Domain/Favourite/FavouritePokemon.swift`, `Domain/Heartbeat/` (`HeartbeatDeviceInfo`, `HeartbeatRecord`); mỗi kiểu một file.

```swift
import Foundation

/// Tài khoản đang đăng nhập trên máy này (không chứa token).
public struct Session: Equatable, Sendable {
    public let userId: String
    public let email: String
    public let displayName: String
    public let loggedInAt: Date
    public init(userId: String, email: String, displayName: String, loggedInAt: Date) {
        self.userId = userId; self.email = email; self.displayName = displayName; self.loggedInAt = loggedInAt
    }
}

/// Một thiết bị đang đăng nhập (GET v1/me/sessions).
public struct DeviceSession: Equatable, Sendable, Identifiable {
    public let id: String
    public let deviceName: String
    public let createdAt: Date
    public let lastUsedAt: Date
    public let isCurrent: Bool
    public init(id: String, deviceName: String, createdAt: Date, lastUsedAt: Date, isCurrent: Bool) {
        self.id = id; self.deviceName = deviceName; self.createdAt = createdAt; self.lastUsedAt = lastUsedAt
        self.isCurrent = isCurrent
    }
}

public struct FavouritePokemon: Equatable, Sendable {
    public let pokemon: PokemonSummary
    public let addedAt: Date
    public init(pokemon: PokemonSummary, addedAt: Date) { self.pokemon = pokemon; self.addedAt = addedAt }
}

/// Thông tin gửi heartbeat (api.md §11.1), AppShell đọc mỗi lần gửi.
public struct HeartbeatDeviceInfo: Equatable, Sendable {
    public let flavor: String          // ENV_NAME
    public let appVersion: String
    public let buildNumber: Int
    public let osVersion: String       // UIDevice.current.systemVersion
    public let deviceModel: String     // = X-Device-Name
    public let locale: String          // "en" | "vi"
    public let pushEnabled: Bool
    public init(flavor: String, appVersion: String, buildNumber: Int, osVersion: String, deviceModel: String,
                locale: String, pushEnabled: Bool) {
        self.flavor = flavor; self.appVersion = appVersion; self.buildNumber = buildNumber; self.osVersion = osVersion
        self.deviceModel = deviceModel; self.locale = locale; self.pushEnabled = pushEnabled
    }
}

public struct HeartbeatRecord: Equatable, Sendable {
    public let sentAt: Date
    public let signature: String
    public init(sentAt: Date, signature: String) { self.sentAt = sentAt; self.signature = signature }
}
```

### 5.3. Protocol repository — `Domain/<Tính năng>/<Tên>Repository.swift` (đã chạy thử)

> **I31a:** một file một protocol (không còn `Domain/Repositories.swift`); khối code dưới gộp cho dễ đọc.
>
> | Protocol | File trong `Domain/` | Cài đặt trong `AppData/` |
> |---|---|---|
> | `PokemonRepository` | `Pokemon/` | `Pokemon/PokemonRepositoryImpl.swift` |
> | `FavouritesRepository` | `Favourite/` | `Favourite/FavouritesRepositoryImpl.swift` |
> | `AuthRepository` | `Auth/` | `Auth/AuthRepositoryImpl.swift` |
> | `HeartbeatRepository` | `Heartbeat/` | `Heartbeat/HeartbeatRepositoryImpl.swift` |
> | `FeatureFlagsRepository` | `FeatureFlags/` | `FeatureFlags/FeatureFlagsRepositoryImpl.swift` |
> | `AppConfigRepository` | `AppUpdate/` | `AppUpdate/AppConfigRepositoryImpl.swift` |
> | `CreditRepository` | `Credit/` | `Credit/CreditRepositoryImpl.swift` |
> | `QuizRepository` | `Quiz/` | `Quiz/QuizRepositoryImpl.swift` |
> | `EventRepository` | `Events/` | `Events/EventRepositoryImpl.swift` |
> | `ChatbotRepository` | `Chatbot/` | `Chatbot/ChatbotRepositoryImpl.swift` |
> | `PaymentRepository` | `Payment/` | `Payment/PaymentRepositoryImpl.swift` |

```swift
import Core
import Foundation

// Protocol của tầng Data. Cài đặt ở AppData (actor), fake ở TestSupport.
// Mọi lỗi là AppError (typed throws). Luật offline nằm trong repository (offline-first).

public protocol PokemonRepository: Sendable {
    /// GET v1/pokemon?offset&limit=pokemonPageSize → lưu cache → trả trang.
    /// Mất mạng: trả trang từ cache (vị trí liên tục từ offset, `isOffline = true`); cache không có → throw `.noConnection`.
    func page(offset: Int) async throws(AppError) -> PokemonPage
    /// GET v1/pokemon/search?q&limit. 400 `invalid_parameter` → `.notFound`.
    /// Mất mạng: tìm trong cache (tên chứa query, hoặc query là số = id); rỗng → `.notFound`.
    func search(_ query: String) async throws(AppError) -> SearchOutcome
    /// GET v1/pokemon/{id} → lưu cache. Mất mạng: cache (`isOffline = true`), không có → throw `.noConnection`.
    func detail(id: Int) async throws(AppError) -> Snapshot<PokemonDetail>
}

/// Favourite: server là nguồn chuẩn, SwiftData là cache. Logic lạc quan / hoàn tác nằm ở FavouritesStore.
public protocol FavouritesRepository: Sendable {
    /// Cache, mới thêm trước.
    func cached() async throws(AppError) -> [FavouritePokemon]
    /// GET v1/me/favourites → thay cả cache → trả list mới.
    func fetch() async throws(AppError) -> [FavouritePokemon]
    /// PUT v1/me/favourites/{id} rồi ghi cache.
    func add(_ pokemon: PokemonSummary, addedAt: Date) async throws(AppError)
    /// DELETE v1/me/favourites/{id} rồi xóa khỏi cache.
    func remove(pokemonId: Int) async throws(AppError)
    /// Chỉ xóa cache (logout / 401).
    func clearCache() async
}

public protocol AuthRepository: Sendable {
    /// Đọc Keychain đồng bộ (gọi lúc khởi động). nil = chưa đăng nhập.
    func storedSession() -> Session?
    /// Token cho HTTPClient.
    func token() async -> String?
    /// POST v1/auth/google → lưu Keychain. Token Google bị từ chối → `.server(401, "invalid_google_token")`.
    func login(googleIdToken: String) async throws(AppError) -> Session
    /// POST v1/auth/logout. Không đụng dữ liệu cục bộ.
    func logout() async throws(AppError)
    /// Xóa Keychain + token trong bộ nhớ. Lỗi Keychain chỉ ghi log.
    func clearLocal() async
    /// GET v1/me → Session mới (giữ loggedInAt), lưu Keychain.
    func refreshAccount() async throws(AppError) -> Session
    func sessions() async throws(AppError) -> [DeviceSession]
    func revokeSession(id: String) async throws(AppError)
}

public protocol HeartbeatRepository: Sendable {
    func installationId() async -> String
    func lastSent() async -> HeartbeatRecord?
    func send(_ info: HeartbeatDeviceInfo, installationId: String) async throws(AppError)
    func saveLastSent(_ record: HeartbeatRecord) async
}
```

### 5.4. `AppState/FavouritesStore.swift` (đã chạy thử)

Tab Favourite đọc `items` / `syncState`; Details đọc `isFavourite(id)` và gọi `toggle`. Thứ tự `items`: mới thêm trước.

```swift
import Core
import Domain
import Foundation
import Observation

/// Danh sách favourite dùng chung cho tab Favourite, nút tim ở Details. SwiftUI quan sát trực tiếp.
@MainActor @Observable
public final class FavouritesStore {
    public enum SyncState: Equatable, Sendable { case idle, syncing, synced, failed(AppError) }

    public private(set) var items: [FavouritePokemon] = []
    public private(set) var syncState: SyncState = .idle

    @ObservationIgnored private let repository: any FavouritesRepository
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private var syncTask: Task<Void, Never>?
    @ObservationIgnored private var generation = 0     // tăng khi clear(): kết quả sync cũ bị bỏ

    public init(repository: any FavouritesRepository, now: @escaping @Sendable () -> Date = Date.init) {
        self.repository = repository
        self.now = now
    }

    public func isFavourite(_ pokemonId: Int) -> Bool { items.contains { $0.pokemon.id == pokemonId } }

    /// Nạp cache (lúc khởi động khi đã đăng nhập). Lỗi bỏ qua.
    public func loadCache() async {
        if let cached = try? await repository.cached() { items = cached }
    }

    /// Đồng bộ với server. Gọi chồng nhau → dùng chung một lần gọi.
    public func sync() async {
        if let syncTask { return await syncTask.value }
        let started = generation
        let task = Task {
            syncState = .syncing
            do throws(AppError) {
                let fresh = try await repository.fetch()
                guard started == generation else { return }
                items = fresh
                syncState = .synced
            } catch {
                guard started == generation else { return }
                syncState = .failed(error)
            }
        }
        syncTask = task
        await task.value
        syncTask = nil
    }

    /// Lạc quan: đổi `items` ngay → gọi server → lỗi thì hoàn tác (trừ 401: session bị xóa, list cũng bị xóa).
    /// Trả trạng thái mới (true = vừa thêm).
    @discardableResult
    public func toggle(_ pokemon: PokemonSummary) async throws(AppError) -> Bool {
        if isFavourite(pokemon.id) {
            try await remove(pokemonId: pokemon.id)
            return false
        }
        let item = FavouritePokemon(pokemon: pokemon, addedAt: now())
        items.insert(item, at: 0)
        do throws(AppError) {
            try await repository.add(pokemon, addedAt: item.addedAt)
        } catch {
            if !error.isUnauthorized { items.removeAll { $0.pokemon.id == pokemon.id } }
            throw error
        }
        return true
    }

    public func remove(pokemonId: Int) async throws(AppError) {
        guard let index = items.firstIndex(where: { $0.pokemon.id == pokemonId }) else { return }
        let removed = items.remove(at: index)
        do throws(AppError) {
            try await repository.remove(pokemonId: pokemonId)
        } catch {
            if !error.isUnauthorized, !isFavourite(pokemonId) { items.insert(removed, at: min(index, items.count)) }
            throw error
        }
    }

    /// Logout / 401.
    public func clear() async {
        generation += 1
        items = []
        syncState = .idle
        await repository.clearCache()
    }
}
```

### 5.5. `AppState/SessionStore.swift` (đã chạy thử)

```swift
import Core
import Domain
import Foundation
import Observation

/// Phiên đăng nhập hiện tại, dùng chung toàn app. Đăng nhập xong → đồng bộ favourite; đăng xuất / 401 → xóa favourite.
@MainActor @Observable
public final class SessionStore {
    public private(set) var session: Session?
    public var isLoggedIn: Bool { session != nil }

    @ObservationIgnored private let auth: any AuthRepository
    @ObservationIgnored private let favourites: FavouritesStore

    public init(auth: any AuthRepository, favourites: FavouritesStore) {
        self.auth = auth
        self.favourites = favourites
        session = auth.storedSession()
    }

    /// Khởi động app khi đã đăng nhập: nạp cache favourite, đồng bộ nền, làm mới tên / email.
    public func start() async {
        guard isLoggedIn else { return }
        await favourites.loadCache()
        async let sync: Void = favourites.sync()
        async let account: Void = refreshAccount()
        _ = await (sync, account)
    }

    public func login(googleIdToken: String) async throws(AppError) {
        session = try await auth.login(googleIdToken: googleIdToken)
        Task { await favourites.sync() }        // không chờ: màn login đóng ngay
    }

    /// Báo server (lỗi bỏ qua: token vẫn bị bỏ ở máy) rồi xóa cục bộ.
    public func logout() async {
        try? await auth.logout()
        await signOutLocally()
    }

    /// HTTPClient nhận 401 cho `token`: chỉ xử lý nếu đó vẫn là token hiện tại (nhiều 401 cùng lúc → một lần).
    public func handleUnauthorized(token: String) async {
        guard isLoggedIn, await auth.token() == token else { return }
        await signOutLocally()
    }

    public func refreshAccount() async {
        guard let current = session, let fresh = try? await auth.refreshAccount(), fresh.userId == current.userId else { return }
        session = fresh
    }

    public func sessions() async throws(AppError) -> [DeviceSession] { try await auth.sessions() }
    public func revokeSession(id: String) async throws(AppError) { try await auth.revokeSession(id: id) }

    private func signOutLocally() async {
        await auth.clearLocal()
        session = nil
        await favourites.clear()
    }
}
```

### 5.6. `AppState/HeartbeatScheduler.swift` (đặc tả, I14)

```swift
@MainActor @Observable   // không cần quan sát, nhưng giữ @MainActor cho đơn giản
public final class HeartbeatScheduler {
    public init(repository: any HeartbeatRepository, now: @escaping @Sendable () -> Date = Date.init)
    /// Gửi nếu cần. Đang gửi → bỏ qua (không xếp hàng). Lỗi → log, không lưu lastSent.
    public func trigger(info: HeartbeatDeviceInfo, userId: String?) async
}
```

Logic `trigger`: `signature = "\(userId ?? "null")|\(info.locale)|\(info.pushEnabled)"`; `last = await repository.lastSent()`; nếu `last?.signature == signature` và `0 <= now - last.sentAt < 15 phút` → không gửi. Ngược lại `try await repository.send(info, installationId: await repository.installationId())` → thành công `saveLastSent(HeartbeatRecord(sentAt: now, signature))`. Test: < 15 phút cùng signature bỏ qua; đổi signature gửi ngay; đúng 15 phút gửi; lỗi không lưu; hai trigger chồng nhau chỉ một lần gửi.

## 6. `AppData`

`@Model` chỉ dùng trong `@ModelActor` (actor có `modelContext` riêng) — ra ngoài luôn là struct Domain. Repository là `struct` / `final class` `Sendable`. Mạng trước, mất mạng đọc cache; ghi cache lỗi chỉ log.

### 6.1. DTO — `AppData/<Tính năng>/` (đã chạy thử)

> **I31a:** mỗi DTO một file cùng tên: `AppData/Pokemon/` (`PokemonItemDTO`, `PokemonListDTO`, `PokemonSearchDTO`, `PokemonDetailDTO`), `AppData/Favourite/FavouriteListDTO.swift` (kèm `FavouriteItemDTO`), `AppData/Auth/` (`UserDTO`, `SessionTokensDTO`, `LoginResultDTO`, `RefreshResultDTO`, `RefreshTokenBody`, `GoogleLoginBody`, `DeviceSessionListDTO` kèm `DeviceSessionDTO`).

```swift
import Domain
import Foundation

// JSON của backend (api.md §2–§6). Tên field y hệt JSON. Field không dùng bỏ qua.

struct PokemonItemDTO: Decodable, Sendable {
    let id: Int
    let name: String
    let imageUrl: URL
    let thumbnailUrl: URL
    var model: PokemonSummary { PokemonSummary(id: id, name: name, imageURL: imageUrl, thumbnailURL: thumbnailUrl) }
}

struct PokemonListDTO: Decodable, Sendable { let total: Int; let items: [PokemonItemDTO] }
struct PokemonSearchDTO: Decodable, Sendable { let items: [PokemonItemDTO] }

struct PokemonDetailDTO: Decodable, Sendable {
    struct Ability: Decodable, Sendable { let name: String; let isHidden: Bool }
    struct Stat: Decodable, Sendable { let name: String; let baseValue: Int }
    struct Condition: Decodable, Sendable { let trigger: String; let minLevel: Int?; let item: String? }
    struct Node: Decodable, Sendable { let pokemon: PokemonItemDTO; let condition: Condition?; let evolvesTo: [Node] }

    let id: Int
    let name: String
    let imageUrl: URL
    let thumbnailUrl: URL
    let heightDecimeters: Int
    let weightHectograms: Int
    let baseExperience: Int?
    let types: [String]
    let abilities: [Ability]
    let stats: [Stat]
    let evolutionChain: Node

    var model: PokemonDetail {
        PokemonDetail(
            summary: PokemonSummary(id: id, name: name, imageURL: imageUrl, thumbnailURL: thumbnailUrl),
            heightDecimeters: heightDecimeters,
            weightHectograms: weightHectograms,
            baseExperience: baseExperience,
            types: types.map(PokemonType.init(key:)),
            abilities: abilities.map { PokemonAbility(name: $0.name, isHidden: $0.isHidden) },
            stats: stats.map { PokemonStat(type: StatType(key: $0.name), baseValue: $0.baseValue) },
            evolutionChain: Self.stage(evolutionChain, isRoot: true)
        )
    }

    private static func stage(_ node: Node, isRoot: Bool) -> EvolutionStage {
        EvolutionStage(
            pokemon: node.pokemon.model,
            condition: isRoot ? nil : node.condition.map {
                EvolutionCondition(trigger: EvolutionTrigger(key: $0.trigger), minLevel: $0.minLevel, item: $0.item)
            },
            evolvesTo: node.evolvesTo.map { stage($0, isRoot: false) }
        )
    }
}

struct FavouriteListDTO: Decodable, Sendable { let items: [FavouriteItemDTO] }
struct FavouriteItemDTO: Decodable, Sendable {
    let pokemon: PokemonItemDTO
    let addedAt: Date
    var model: FavouritePokemon { FavouritePokemon(pokemon: pokemon.model, addedAt: addedAt) }
}

struct UserDTO: Decodable, Sendable { let id: String; let email: String; let displayName: String }
struct SessionTokenDTO: Decodable, Sendable { let token: String; let expiresAt: Date }
struct LoginResultDTO: Decodable, Sendable { let status: String; let session: SessionTokenDTO?; let user: UserDTO? }
struct DeviceSessionListDTO: Decodable, Sendable { let items: [DeviceSessionDTO] }
struct DeviceSessionDTO: Decodable, Sendable {
    let id: String; let deviceName: String; let createdAt: Date; let lastUsedAt: Date; let current: Bool
    var model: DeviceSession {
        DeviceSession(id: id, deviceName: deviceName, createdAt: createdAt, lastUsedAt: lastUsedAt, isCurrent: current)
    }
}
struct GoogleLoginBody: Encodable, Sendable { let idToken: String }
```

### 6.2. Bảng SwiftData và `AppDatabase` (đã chạy thử)

> **I31a:** `AppData/Pokemon/CachedPokemon.swift`, `AppData/Favourite/CachedFavourite.swift`, `AppData/Shared/` (`CacheValue.swift`, `AppDatabase.swift`). Tên class `@Model` và schema không đổi.

```swift
import Domain
import Foundation
import SwiftData

// Bảng SwiftData. Chỉ dùng BÊN TRONG các @ModelActor của AppData — không bao giờ trả ra ngoài
// (PersistentModel không Sendable). Ra ngoài luôn là struct Domain.

@Model
final class CachedPokemon {
    @Attribute(.unique) var id: Int
    var name: String
    var imageURL: URL
    var thumbnailURL: URL
    /// Vị trí trong list (0, 1, 2...). -1 = chưa biết (chỉ thấy qua search / detail).
    var position: Int
    /// `PokemonDetailRecord` đã encode JSON; nil = chưa tải detail.
    var detailData: Data?

    init(_ summary: PokemonSummary, position: Int = -1) {
        id = summary.id
        name = summary.name
        imageURL = summary.imageURL
        thumbnailURL = summary.thumbnailURL
        self.position = position
    }

    func update(_ summary: PokemonSummary) {
        name = summary.name
        imageURL = summary.imageURL
        thumbnailURL = summary.thumbnailURL
    }

    var summary: PokemonSummary { PokemonSummary(id: id, name: name, imageURL: imageURL, thumbnailURL: thumbnailURL) }
}

@Model
final class CachedFavourite {
    @Attribute(.unique) var pokemonId: Int
    var name: String
    var imageURL: URL
    var thumbnailURL: URL
    var addedAt: Date

    init(_ favourite: FavouritePokemon) {
        pokemonId = favourite.pokemon.id
        name = favourite.pokemon.name
        imageURL = favourite.pokemon.imageURL
        thumbnailURL = favourite.pokemon.thumbnailURL
        addedAt = favourite.addedAt
    }

    var model: FavouritePokemon {
        FavouritePokemon(pokemon: PokemonSummary(id: pokemonId, name: name, imageURL: imageURL, thumbnailURL: thumbnailURL),
                         addedAt: addedAt)
    }
}

/// Giá trị lẻ (vd. tổng số Pokémon).
@Model
final class CacheValue {
    @Attribute(.unique) var key: String
    var number: Int
    init(key: String, number: Int) { self.key = key; self.number = number }
}

public enum AppDatabase {
    static let schema = Schema([CachedPokemon.self, CachedFavourite.self, CacheValue.self])

    /// App: file mặc định trong Application Support. Test: `inMemory: true`.
    /// Đổi schema khi chưa phát hành: lỗi mở store → xóa store rồi tạo lại (chỉ là cache).
    public static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        do {
            return try ModelContainer(for: schema, configurations: configuration)
        } catch where !inMemory {
            try? FileManager.default.removeItem(at: configuration.url)
            return try ModelContainer(for: schema, configurations: configuration)
        }
    }
}
```

### 6.3. `AppData/Pokemon/PokemonSummaryRecord.swift`, `PokemonDetailRecord.swift` (đã chạy thử)

```swift
import Domain
import Foundation

// Bản ghi Codable của detail, lưu thành `Data` trong cột `CachedPokemon.detailData` (cây tiến hóa lồng nhau,
// không cần truy vấn → không tách bảng). Domain không biết các kiểu này. Enum lưu bằng rawValue (key API).

struct PokemonSummaryRecord: Codable, Sendable, Equatable {
    let id: Int
    let name: String
    let imageURL: URL
    let thumbnailURL: URL

    init(_ model: PokemonSummary) {
        id = model.id; name = model.name; imageURL = model.imageURL; thumbnailURL = model.thumbnailURL
    }
    var model: PokemonSummary { PokemonSummary(id: id, name: name, imageURL: imageURL, thumbnailURL: thumbnailURL) }
}

struct PokemonDetailRecord: Codable, Sendable, Equatable {
    struct Ability: Codable, Sendable, Equatable { let name: String; let isHidden: Bool }
    struct Stat: Codable, Sendable, Equatable { let type: String; let baseValue: Int }
    struct Condition: Codable, Sendable, Equatable { let trigger: String; let minLevel: Int?; let item: String? }
    struct Stage: Codable, Sendable, Equatable {
        let pokemon: PokemonSummaryRecord
        let condition: Condition?
        let evolvesTo: [Stage]
    }

    let summary: PokemonSummaryRecord
    let heightDecimeters: Int
    let weightHectograms: Int
    let baseExperience: Int?
    let types: [String]
    let abilities: [Ability]
    let stats: [Stat]
    let evolutionChain: Stage

    init(_ model: PokemonDetail) {
        summary = PokemonSummaryRecord(model.summary)
        heightDecimeters = model.heightDecimeters
        weightHectograms = model.weightHectograms
        baseExperience = model.baseExperience
        types = model.types.map(\.rawValue)
        abilities = model.abilities.map { Ability(name: $0.name, isHidden: $0.isHidden) }
        stats = model.stats.map { Stat(type: $0.type.rawValue, baseValue: $0.baseValue) }
        evolutionChain = Self.stage(model.evolutionChain)
    }

    var model: PokemonDetail {
        PokemonDetail(
            summary: summary.model,
            heightDecimeters: heightDecimeters,
            weightHectograms: weightHectograms,
            baseExperience: baseExperience,
            types: types.map(PokemonType.init(key:)),
            abilities: abilities.map { PokemonAbility(name: $0.name, isHidden: $0.isHidden) },
            stats: stats.map { PokemonStat(type: StatType(key: $0.type), baseValue: $0.baseValue) },
            evolutionChain: Self.model(evolutionChain)
        )
    }

    private static func stage(_ s: EvolutionStage) -> Stage {
        Stage(pokemon: PokemonSummaryRecord(s.pokemon),
              condition: s.condition.map { Condition(trigger: $0.trigger.rawValue, minLevel: $0.minLevel, item: $0.item) },
              evolvesTo: s.evolvesTo.map(stage))
    }

    private static func model(_ s: Stage) -> EvolutionStage {
        EvolutionStage(pokemon: s.pokemon.model,
                       condition: s.condition.map { EvolutionCondition(trigger: EvolutionTrigger(key: $0.trigger),
                                                                       minLevel: $0.minLevel, item: $0.item) },
                       evolvesTo: s.evolvesTo.map(model))
    }
}
```

### 6.4. `AppData/Pokemon/PokemonCache.swift` (đã chạy thử)

```swift
import Domain
import Foundation
import SwiftData

/// Đọc / ghi cache Pokémon trên một ModelContext riêng (@ModelActor = actor có context của nó).
@ModelActor
actor PokemonCache {
    private static let totalKey = "pokemon.total"

    /// Lưu một trang: gán vị trí offset + i; vị trí đó đang thuộc Pokémon khác → bỏ vị trí của Pokémon kia.
    func savePage(offset: Int, items: [PokemonSummary], total: Int) throws {
        let positions = offset..<(offset + items.count)
        let lower = positions.lowerBound, upper = positions.upperBound
        let ids = items.map(\.id)
        let stale = try modelContext.fetch(FetchDescriptor<CachedPokemon>(
            predicate: #Predicate { $0.position >= lower && $0.position < upper && !ids.contains($0.id) }))
        for row in stale { row.position = -1 }
        for (index, item) in items.enumerated() { upsert(item).position = offset + index }
        try setNumber(total, for: Self.totalKey)
        try modelContext.save()
    }

    /// Các Pokémon ở vị trí offset, offset+1... liên tục (dừng ở chỗ trống đầu tiên), tối đa limit.
    func page(offset: Int, limit: Int) throws -> [PokemonSummary] {
        let upper = offset + limit
        var descriptor = FetchDescriptor<CachedPokemon>(
            predicate: #Predicate { $0.position >= offset && $0.position < upper },
            sortBy: [SortDescriptor(\.position)])
        descriptor.fetchLimit = limit
        var result: [PokemonSummary] = []
        for (index, row) in try modelContext.fetch(descriptor).enumerated() {
            guard row.position == offset + index else { break }
            result.append(row.summary)
        }
        return result
    }

    func total() throws -> Int? {
        let key = Self.totalKey
        return try modelContext.fetch(FetchDescriptor<CacheValue>(predicate: #Predicate { $0.key == key })).first?.number
    }

    func saveSummaries(_ items: [PokemonSummary]) throws {
        for item in items { upsert(item) }
        try modelContext.save()
    }

    /// Tên chứa `query` (đã lowercase), hoặc query là số và bằng id. Sắp theo id.
    func search(_ query: String, limit: Int) throws -> [PokemonSummary] {
        let id = Int(query) ?? -1
        var descriptor = FetchDescriptor<CachedPokemon>(
            predicate: #Predicate { $0.name.contains(query) || $0.id == id },
            sortBy: [SortDescriptor(\.id)])
        descriptor.fetchLimit = limit
        return try modelContext.fetch(descriptor).map(\.summary)
    }

    func saveDetail(_ detail: PokemonDetail) throws {
        upsert(detail.summary).detailData = try JSONEncoder().encode(PokemonDetailRecord(detail))
        try modelContext.save()
    }

    func detail(id: Int) throws -> PokemonDetail? {
        guard let data = try row(id: id)?.detailData else { return nil }
        return try JSONDecoder().decode(PokemonDetailRecord.self, from: data).model
    }

    // MARK: - Helper

    private func row(id: Int) throws -> CachedPokemon? {
        try modelContext.fetch(FetchDescriptor<CachedPokemon>(predicate: #Predicate { $0.id == id })).first
    }

    /// Có rồi → cập nhật tên / ảnh (giữ vị trí + detail); chưa có → thêm.
    @discardableResult
    private func upsert(_ summary: PokemonSummary) -> CachedPokemon {
        if let existing = try? row(id: summary.id) {
            existing.update(summary)
            return existing
        }
        let created = CachedPokemon(summary)
        modelContext.insert(created)
        return created
    }

    private func setNumber(_ number: Int, for key: String) throws {
        if let existing = try modelContext.fetch(FetchDescriptor<CacheValue>(predicate: #Predicate { $0.key == key })).first {
            existing.number = number
        } else {
            modelContext.insert(CacheValue(key: key, number: number))
        }
    }
}
```

### 6.5. `AppData/Pokemon/PokemonRepositoryImpl.swift` (đã chạy thử)

```swift
import Core
import Domain
import Foundation
import Networking
import os
import SwiftData

/// Mạng trước, cache sau (offline-first). Ghi cache lỗi → chỉ log, vẫn trả dữ liệu mạng.
public struct PokemonRepositoryImpl: PokemonRepository {
    private let client: HTTPClient
    private let cache: PokemonCache
    private let log = Logger(subsystem: "pokepoke", category: "PokemonRepository")

    public init(client: HTTPClient, container: ModelContainer) {
        self.client = client
        cache = PokemonCache(modelContainer: container)
    }

    public func page(offset: Int) async throws(AppError) -> PokemonPage {
        let request = HTTPRequest(.get, "v1/pokemon", query: [
            URLQueryItem(name: "offset", value: String(offset)),
            URLQueryItem(name: "limit", value: String(pokemonPageSize)),
        ])
        do throws(AppError) {
            let dto = try await client.send(request, as: PokemonListDTO.self)
            let items = dto.items.map(\.model)
            do { try await cache.savePage(offset: offset, items: items, total: dto.total) } catch { log.error("savePage: \(error)") }
            return PokemonPage(items: items, isOffline: false, endReached: items.isEmpty || offset + items.count >= dto.total)
        } catch .noConnection {
            let cached = (try? await cache.page(offset: offset, limit: pokemonPageSize)) ?? []
            guard !cached.isEmpty else { throw .noConnection }
            let total = (try? await cache.total()) ?? nil
            return PokemonPage(items: cached, isOffline: true, endReached: total.map { offset + cached.count >= $0 } ?? false)
        }
    }

    public func search(_ query: String) async throws(AppError) -> SearchOutcome {
        let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else { return .notFound }
        let request = HTTPRequest(.get, "v1/pokemon/search", query: [
            URLQueryItem(name: "q", value: normalized),
            URLQueryItem(name: "limit", value: String(pokemonSearchLimit)),
        ])
        do throws(AppError) {
            let items = try await client.send(request, as: PokemonSearchDTO.self).items.map(\.model)
            do { try await cache.saveSummaries(items) } catch { log.error("saveSummaries: \(error)") }
            return items.isEmpty ? .notFound : .found(items, isOffline: false)
        } catch .server(status: 400, code: "invalid_parameter") {
            return .notFound
        } catch .noConnection {
            let cached = (try? await cache.search(normalized, limit: pokemonSearchLimit)) ?? []
            guard !cached.isEmpty else { throw .noConnection }
            return .found(cached, isOffline: true)
        }
    }

    public func detail(id: Int) async throws(AppError) -> Snapshot<PokemonDetail> {
        do throws(AppError) {
            let detail = try await client.send(HTTPRequest(.get, "v1/pokemon/\(id)"), as: PokemonDetailDTO.self).model
            do { try await cache.saveDetail(detail) } catch { log.error("saveDetail: \(error)") }
            return Snapshot(detail, isOffline: false)
        } catch .noConnection {
            guard let cached = (try? await cache.detail(id: id)) ?? nil else { throw .noConnection }
            return Snapshot(cached, isOffline: true)
        }
    }
}
```

### 6.6. `AppData/Favourite/FavouritesRepositoryImpl.swift` (đã chạy thử)

> **I31a:** `actor FavouritesCache` nằm ở `AppData/Favourite/FavouritesCache.swift`.

```swift
import Core
import Domain
import Foundation
import Networking
import os
import SwiftData

@ModelActor
actor FavouritesCache {
    func all() throws -> [FavouritePokemon] {
        try modelContext.fetch(FetchDescriptor<CachedFavourite>(sortBy: [SortDescriptor(\.addedAt, order: .reverse)])).map(\.model)
    }

    func replaceAll(_ items: [FavouritePokemon]) throws {
        try modelContext.delete(model: CachedFavourite.self)
        for item in items { modelContext.insert(CachedFavourite(item)) }
        try modelContext.save()
    }

    func insert(_ item: FavouritePokemon) throws {
        let id = item.pokemon.id
        if try modelContext.fetch(FetchDescriptor<CachedFavourite>(predicate: #Predicate { $0.pokemonId == id })).isEmpty {
            modelContext.insert(CachedFavourite(item))
            try modelContext.save()
        }
    }

    func delete(pokemonId: Int) throws {
        try modelContext.delete(model: CachedFavourite.self, where: #Predicate { $0.pokemonId == pokemonId })
        try modelContext.save()
    }

    func clear() throws {
        try modelContext.delete(model: CachedFavourite.self)
        try modelContext.save()
    }
}

public struct FavouritesRepositoryImpl: FavouritesRepository {
    private let client: HTTPClient
    private let cache: FavouritesCache
    private let log = Logger(subsystem: "pokepoke", category: "FavouritesRepository")

    public init(client: HTTPClient, container: ModelContainer) {
        self.client = client
        cache = FavouritesCache(modelContainer: container)
    }

    public func cached() async throws(AppError) -> [FavouritePokemon] {
        do { return try await cache.all() } catch { throw .storage }
    }

    public func fetch() async throws(AppError) -> [FavouritePokemon] {
        let items = try await client.send(HTTPRequest(.get, "v1/me/favourites"), as: FavouriteListDTO.self).items.map(\.model)
        do { try await cache.replaceAll(items) } catch { log.error("replaceAll: \(error)") }
        return items
    }

    public func add(_ pokemon: PokemonSummary, addedAt: Date) async throws(AppError) {
        try await client.send(HTTPRequest(.put, "v1/me/favourites/\(pokemon.id)"))
        do { try await cache.insert(FavouritePokemon(pokemon: pokemon, addedAt: addedAt)) } catch { log.error("insert: \(error)") }
    }

    public func remove(pokemonId: Int) async throws(AppError) {
        try await client.send(HTTPRequest(.delete, "v1/me/favourites/\(pokemonId)"))
        do { try await cache.delete(pokemonId: pokemonId) } catch { log.error("delete: \(error)") }
    }

    public func clearCache() async {
        do { try await cache.clear() } catch { log.error("clear: \(error)") }
    }
}
```

### 6.7. `AppData/Auth/AuthRepositoryImpl.swift` (đã chạy thử; I17 đổi sang cặp token — §11)

> **I31a:** `TokenStore` nằm ở `AppData/Auth/TokenStore.swift`.

```swift
import Core
import Domain
import Foundation
import Networking
import os
import Synchronization

/// Token hiện tại trong bộ nhớ (nạp từ Keychain khi tạo). HTTPClient đọc mỗi request.
public final class TokenStore: Sendable {
    private let value: Mutex<String?>
    public init(secure: any SecureStore) { value = Mutex((try? secure.string(AuthRepositoryImpl.Key.token)) ?? nil) }
    public var current: String? { value.withLock { $0 } }
    func set(_ token: String?) { value.withLock { $0 = token } }
}

/// Session trong Keychain (service "<bundleId>.auth", khóa plan.md §7). Token giữ thêm trong bộ nhớ.
public final class AuthRepositoryImpl: AuthRepository {
    enum Key {
        static let token = "token", expiresAt = "expires_at", userId = "user_id", email = "email"
        static let displayName = "display_name", loggedInAt = "logged_in_at"
    }

    private let client: HTTPClient
    private let secure: any SecureStore
    private let tokens: TokenStore
    private let now: @Sendable () -> Date
    private let log = Logger(subsystem: "pokepoke", category: "AuthRepository")

    /// `tokens` dùng chung với closure `token` của HTTPClient (AppContainer tạo TokenStore trước cả hai).
    public init(client: HTTPClient, secure: any SecureStore, tokens: TokenStore,
                now: @escaping @Sendable () -> Date = Date.init) {
        self.client = client
        self.secure = secure
        self.tokens = tokens
        self.now = now
    }

    public func storedSession() -> Session? {
        guard let userId = try? secure.string(Key.userId), let email = try? secure.string(Key.email),
              let name = try? secure.string(Key.displayName),
              let loggedIn = (try? secure.string(Key.loggedInAt))?.flatMap(Double.init) else { return nil }
        return Session(userId: userId, email: email, displayName: name, loggedInAt: Date(timeIntervalSince1970: loggedIn))
    }

    public func token() async -> String? { tokens.current }

    public func login(googleIdToken: String) async throws(AppError) -> Session {
        let body = try await appErrorOf { try JSONCoding.encoder.encode(GoogleLoginBody(idToken: googleIdToken)) }
        let result = try await client.send(HTTPRequest(.post, "v1/auth/google", body: body, sendsToken: false),
                                           as: LoginResultDTO.self)
        guard result.status == "authenticated", let token = result.session, let user = result.user else { throw .invalidData }
        let session = Session(userId: user.id, email: user.email, displayName: user.displayName, loggedInAt: now())
        do {
            // user_id ghi cuối: thiếu user_id = chưa đăng nhập (ghi dở không thành session hỏng).
            try secure.set(token.token, Key.token)
            try secure.set(String(token.expiresAt.timeIntervalSince1970), Key.expiresAt)
            try secure.set(user.email, Key.email)
            try secure.set(user.displayName, Key.displayName)
            try secure.set(String(session.loggedInAt.timeIntervalSince1970), Key.loggedInAt)
            try secure.set(user.id, Key.userId)
        } catch {
            throw .storage
        }
        tokens.set(token.token)
        return session
    }

    public func logout() async throws(AppError) {
        try await client.send(HTTPRequest(.post, "v1/auth/logout"))
    }

    public func clearLocal() async {
        tokens.set(nil)
        do { try secure.removeAll() } catch { log.error("Keychain removeAll: \(error)") }
    }

    public func refreshAccount() async throws(AppError) -> Session {
        let user = try await client.send(HTTPRequest(.get, "v1/me"), as: UserDTO.self)
        guard let current = storedSession(), current.userId == user.id else { throw .notFound }
        do {
            try secure.set(user.email, Key.email)
            try secure.set(user.displayName, Key.displayName)
        } catch {
            throw .storage
        }
        return Session(userId: user.id, email: user.email, displayName: user.displayName, loggedInAt: current.loggedInAt)
    }

    public func sessions() async throws(AppError) -> [DeviceSession] {
        try await client.send(HTTPRequest(.get, "v1/me/sessions"), as: DeviceSessionListDTO.self).items.map(\.model)
    }

    public func revokeSession(id: String) async throws(AppError) {
        try await client.send(HTTPRequest(.delete, "v1/me/sessions/\(id)"))
    }
}
```

### 6.8. `AppData/Heartbeat/HeartbeatRepositoryImpl.swift` (đặc tả, I14)

`public struct HeartbeatRepositoryImpl: HeartbeatRepository`, init `(client: HTTPClient, store: any KeyValueStore)`:
- `installationId()`: đọc `heartbeat.installation_id`; thiếu → `UUID().uuidString.lowercased()` rồi lưu.
- `send(info, installationId)`: `POST v1/heartbeat`, body JSON (encode bằng `JSONCoding.encoder` trong `appErrorOf`) `struct HeartbeatBody: Encodable { installationId, platform = "ios", flavor, appVersion, buildNumber, osVersion, deviceModel, locale, pushEnabled }` (api.md §11.1), 204.
- `lastSent()` / `saveLastSent`: `heartbeat.last_sent_at` (epoch giây, `Double` dạng chuỗi) + `heartbeat.last_sent_signature`; thiếu một trong hai → nil.

### 6.9. Test AppData (mẫu đã chạy thử)

```swift
import Core
import Domain
import Foundation
import SwiftData
import Testing
import TestSupport
@testable import AppData
@testable import Networking

func fixture(_ name: String) throws -> String {
    let url = try #require(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures"))
    return try String(contentsOf: url, encoding: .utf8)
}

func makeClient(_ transport: FakeTransport) throws -> HTTPClient {
    HTTPClient(baseURL: try #require(URL(string: "https://dev.pokepoke-khang.duckdns.org/")), transport: transport,
               headers: { [:] }, token: { nil }, onUnauthorized: { _ in })
}

struct PokemonRepositoryTests {
    let transport = FakeTransport()
    let database: ModelContainer
    let repository: PokemonRepositoryImpl

    init() throws {
        database = try AppDatabase.makeContainer(inMemory: true)
        repository = PokemonRepositoryImpl(client: try makeClient(transport), container: database)
    }

    @Test("online page is parsed and cached, then served offline")
    func pageOfflineFallback() async throws {
        transport.on("GET v1/pokemon", .json(status: 200, body: try fixture("backend_list_0_20")))
        let online = try await repository.page(offset: 0)
        #expect(online.items.count == 20)
        #expect(online.items.first?.name == "bulbasaur")
        #expect(!online.isOffline && !online.endReached)

        transport.on("GET v1/pokemon", .failure(.notConnectedToInternet))
        let offline = try await repository.page(offset: 0)
        #expect(offline.items == online.items)
        #expect(offline.isOffline)
        await #expect(throws: AppError.noConnection) { try await repository.page(offset: 20) }
    }

    @Test("detail with a branching evolution tree survives the cache")
    func detailOffline() async throws {
        transport.on("GET v1/pokemon/133", .json(status: 200, body: try fixture("backend_detail_133")))
        let online = try await repository.detail(id: 133)
        #expect(online.value.evolutionChain.evolvesTo.count > 3)       // Eevee
        #expect(online.value.evolutionChain.condition == nil)

        transport.on("GET v1/pokemon/133", .failure(.timedOut))
        let offline = try await repository.detail(id: 133)
        #expect(offline.value == online.value)
        #expect(offline.isOffline)
    }

    @Test("search: server results, invalid query is notFound, offline searches the cache")
    func search() async throws {
        transport.on("GET v1/pokemon/search", .json(status: 200, body: try fixture("backend_search_pikahcu")))
        guard case .found(let items, false) = try await repository.search(" Pikahcu ") else { Issue.record("not found"); return }
        #expect(items.first?.name == "pikachu")
        #expect(transport.requests.last?.url?.query()?.contains("q=pikahcu") == true)

        transport.on("GET v1/pokemon/search", .json(status: 400, body: #"{"error":{"code":"invalid_parameter"}}"#))
        #expect(try await repository.search("x") == .notFound)

        transport.on("GET v1/pokemon/search", .failure(.notConnectedToInternet))
        guard case .found(let cached, true) = try await repository.search("pika") else { Issue.record("no cache"); return }
        #expect(cached.contains { $0.name == "pikachu" })
        guard case .found(let byId, true) = try await repository.search("25") else { Issue.record("no id"); return }
        #expect(byId.map(\.id) == [25])
    }

    @Test("a Pokémon that moved position no longer occupies its old slot")
    func positionsMove() async throws {
        let cache = PokemonCache(modelContainer: database)
        try await cache.savePage(offset: 0, items: Fixtures.summaries(1...3), total: 10)
        try await cache.savePage(offset: 0, items: [Fixtures.summary(9), Fixtures.summary(2), Fixtures.summary(3)], total: 10)
        #expect(try await cache.page(offset: 0, limit: 20).map(\.id) == [9, 2, 3])
        try await cache.savePage(offset: 4, items: [Fixtures.summary(5)], total: 10)
        #expect(try await cache.page(offset: 0, limit: 20).map(\.id) == [9, 2, 3])   // dừng ở chỗ trống (vị trí 3)
    }
}
```

```swift
import Core
import Domain
import Foundation
import Testing
import TestSupport
@testable import AppData

struct AccountRepositoryTests {
    let transport = FakeTransport()

    @Test("login writes the session to the secure store")
    func login() async throws {
        transport.on("POST v1/auth/google", .json(status: 200, body: """
            {"status":"authenticated","session":{"token":"tok","expiresAt":"2027-01-01T00:00:00Z"},
             "user":{"id":"u1","email":"ash@example.com","displayName":"Ash"}}
            """))
        let secure = InMemorySecureStore()
        let tokens = TokenStore(secure: secure)
        let repository = AuthRepositoryImpl(client: try makeClient(transport), secure: secure, tokens: tokens,
                                            now: { Date(timeIntervalSince1970: 100) })
        let session = try await repository.login(googleIdToken: "g")
        #expect(session.userId == "u1")
        #expect(tokens.current == "tok")
        #expect(repository.storedSession() == session)
        #expect(transport.requests.first?.value(forHTTPHeaderField: "Authorization") == nil)

        await repository.clearLocal()
        #expect(repository.storedSession() == nil)
        #expect(tokens.current == nil)
    }

    @Test("rejected Google token surfaces the server code")
    func rejected() async throws {
        transport.on("POST v1/auth/google", .json(status: 401, body: #"{"error":{"code":"invalid_google_token"}}"#))
        let secure = InMemorySecureStore()
        let repository = AuthRepositoryImpl(client: try makeClient(transport), secure: secure, tokens: TokenStore(secure: secure))
        await #expect(throws: AppError.server(status: 401, code: "invalid_google_token")) {
            try await repository.login(googleIdToken: "g")
        }
    }

    @Test("favourites fetch replaces the cache")
    func favourites() async throws {
        let database = try AppDatabase.makeContainer(inMemory: true)
        let repository = FavouritesRepositoryImpl(client: try makeClient(transport), container: database)
        transport.on("GET v1/me/favourites", .json(status: 200, body: """
            {"items":[{"pokemon":{"id":25,"name":"pikachu","imageUrl":"https://x/a.png","thumbnailUrl":"https://x/t.png"},
                       "addedAt":"2026-12-15T10:00:00Z"}]}
            """))
        #expect(try await repository.fetch().map(\.pokemon.id) == [25])
        #expect(try await repository.cached().map(\.pokemon.id) == [25])
        await repository.clearCache()
        #expect(try await repository.cached().isEmpty)
    }
}
```

Fixture: `Tests/Business/DataTests/Fixtures/backend_list_0_20.json`, `backend_detail_25.json`, `backend_detail_133.json`, `backend_search_pikahcu.json` — tải bằng:

```sh
cd Packages/PokePokeKit/Tests/Business/DataTests/Fixtures && B=https://dev.pokepoke-khang.duckdns.org
curl -sf "$B/v1/pokemon?offset=0&limit=20" -o backend_list_0_20.json
curl -sf "$B/v1/pokemon/25" -o backend_detail_25.json
curl -sf "$B/v1/pokemon/133" -o backend_detail_133.json
curl -sf "$B/v1/pokemon/search?q=pikahcu&limit=20" -o backend_search_pikahcu.json
```

## 7. `Navigation`

### 7.1. `Navigation/Router.swift` (đã chạy thử)

> **I31a:** `AppTab` và `Route` nằm ở `Navigation/AppTab.swift`, `Navigation/Route.swift`.

```swift
import Observation

/// Tab cấp cao nhất, theo thứ tự hiển thị.
public enum AppTab: String, Hashable, Sendable, CaseIterable { case home, favourite, me }

/// Màn được push trong một tab.
public enum Route: Hashable, Sendable {
    case details(pokemonId: Int)
    case sessions

    /// Cần đăng nhập trước khi mở (giống app Android).
    public var requiresLogin: Bool {
        switch self {
        case .details, .sessions: true
        }
    }
}

/// Trạng thái điều hướng của cả app. RootView bind vào các thuộc tính; ViewModel gọi các hàm.
/// Luật: mở route cần đăng nhập khi chưa đăng nhập → hiện sheet Login, đăng nhập xong mới mở;
/// deeplink tới trước khi xong onboarding → giữ lại, mở sau onboarding.
@MainActor @Observable
public final class Router {
    public var selectedTab: AppTab = .home
    /// Mỗi tab một path, RootView bind `$router.homePath`...
    public var homePath: [Route] = []
    public var favouritePath: [Route] = []
    public var mePath: [Route] = []
    public var isLoginPresented = false

    @ObservationIgnored private let isLoggedIn: @MainActor () -> Bool
    @ObservationIgnored private let isOnboardingCompleted: @MainActor () -> Bool
    @ObservationIgnored private var afterLogin: Destination?
    @ObservationIgnored private var afterOnboarding: Destination?

    /// Đích điều hướng: một tab + các route trong tab đó.
    public struct Destination: Equatable, Sendable {
        public let tab: AppTab
        public let routes: [Route]
        public init(tab: AppTab, routes: [Route] = []) { self.tab = tab; self.routes = routes }
    }

    public init(isLoggedIn: @escaping @MainActor () -> Bool, isOnboardingCompleted: @escaping @MainActor () -> Bool) {
        self.isLoggedIn = isLoggedIn
        self.isOnboardingCompleted = isOnboardingCompleted
    }

    public func path(_ tab: AppTab) -> [Route] {
        switch tab {
        case .home: homePath
        case .favourite: favouritePath
        case .me: mePath
        }
    }

    private func setPath(_ routes: [Route], for tab: AppTab) {
        switch tab {
        case .home: homePath = routes
        case .favourite: favouritePath = routes
        case .me: mePath = routes
        }
    }

    /// Mở màn từ gốc của tab (bấm item trong lưới). Thay cả path: trên iPad, cột detail đổi sang Pokémon mới.
    public func show(_ route: Route, in tab: AppTab) { go(Destination(tab: tab, routes: [route])) }

    /// Push thêm trong tab đang chọn (bấm stage tiến hóa trong Details, Me → Sessions).
    public func push(_ route: Route) {
        go(Destination(tab: selectedTab, routes: path(selectedTab) + [route]))
    }

    /// Chọn tab + đặt path (deeplink, notification). Chưa xong onboarding → để dành.
    public func open(_ destination: Destination) {
        guard isOnboardingCompleted() else { afterOnboarding = destination; return }
        go(destination)
    }

    /// Mở sheet Login mà không có đích chờ (nút "Đăng nhập" ở tab Favourite / Me).
    public func presentLogin() {
        afterLogin = nil
        isLoginPresented = true
    }

    /// Sheet Login báo đăng nhập xong: đóng sheet, mở đích đang chờ.
    public func loginSucceeded() {
        isLoginPresented = false
        if let pending = afterLogin {
            afterLogin = nil
            go(pending)
        }
    }

    /// Đóng sheet Login (nút đóng hoặc vuốt xuống): bỏ đích đang chờ.
    public func loginDismissed() {
        isLoginPresented = false
        afterLogin = nil
    }

    /// Onboarding xong: mở deeplink đã để dành (nếu có).
    public func onboardingFinished() {
        if let pending = afterOnboarding {
            afterOnboarding = nil
            go(pending)
        }
    }

    /// Phần route chạy được ngay; gặp route cần đăng nhập → dừng ở đó, mở Login, đăng nhập xong mở cả đích.
    private func go(_ destination: Destination) {
        selectedTab = destination.tab
        if !isLoggedIn(), let index = destination.routes.firstIndex(where: \.requiresLogin) {
            setPath(Array(destination.routes[..<index]), for: destination.tab)
            afterLogin = destination
            isLoginPresented = true
        } else {
            setPath(destination.routes, for: destination.tab)
        }
    }
}
```

### 7.2. `Navigation/DeepLink.swift` (đã chạy thử)

> **I31a:** `RandomPokemonPush` nằm ở `Navigation/RandomPokemonPush.swift`.

```swift
import Foundation

/// Link đã chuẩn hóa: "pokepoke-dev://pokemon/25/" → segments ["pokemon", "25"].
public struct DeepLink: Equatable, Sendable {
    public let segments: [String]
    public init(segments: [String]) { self.segments = segments }
}

public enum DeepLinkParser {
    /// Chỉ nhận đúng `scheme` của bản đang chạy (không phân biệt hoa thường). Host là segment đầu; segment rỗng bị bỏ;
    /// chữ thường hóa; query bỏ qua. Scheme khác → nil.
    public static func parse(_ url: URL, scheme: String) -> DeepLink? {
        guard url.scheme?.lowercased() == scheme.lowercased() else { return nil }
        let host = url.host(percentEncoded: false).map { [$0] } ?? []
        let path = url.path(percentEncoded: false).split(separator: "/").map(String.init)
        return DeepLink(segments: (host + path).filter { !$0.isEmpty }.map { $0.lowercased() })
    }

    /// Bảng route (navigation.md §2). Không khớp → nil.
    public static func destination(for link: DeepLink) -> Router.Destination? {
        switch link.segments {
        case [], ["home"]: Router.Destination(tab: .home)
        case ["favourite"]: Router.Destination(tab: .favourite)
        case ["me"]: Router.Destination(tab: .me)
        case ["me", "sessions"]: Router.Destination(tab: .me, routes: [.sessions])
        case let s where s.count == 2 && s[0] == "pokemon":
            Int(s[1]).flatMap { $0 > 0 ? Router.Destination(tab: .home, routes: [.details(pokemonId: $0)]) : nil }
        default: nil
        }
    }

    /// URL mở Details, dùng cho notification: "<scheme>://pokemon/<id>".
    public static func pokemonURL(id: Int, scheme: String) -> URL? { URL(string: "\(scheme)://pokemon/\(id)") }
}

/// Payload notification Pokémon ngẫu nhiên (api.md §10.3, các field ngoài "aps").
public enum RandomPokemonPush {
    /// type phải là "random_pokemon", pokemonId là chuỗi số nguyên dương; còn lại → nil (bỏ qua).
    /// Nhận `[String: String]` đã lọc từ userInfo (AppDelegate lọc trước để giá trị Sendable).
    public static func pokemonId(from fields: [String: String]) -> Int? {
        guard fields["type"] == "random_pokemon", let id = fields["pokemonId"].flatMap(Int.init), id > 0 else { return nil }
        return id
    }
}
```

## 8. `TestSupport`

### 8.1. `TestSupport/Fakes/FakeTransport.swift` (đã chạy thử)

> **I31a:** `actor Gate` nằm ở `TestSupport/Helpers/Gate.swift`.

```swift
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
    private let recorded = Mutex<[URLRequest]>([])

    public init() {}

    /// vd. `on("GET v1/pokemon", .json(status: 200, body: fixture("backend_list.json")))`
    public func on(_ key: String, _ reply: Reply) { replies.withLock { $0[key] = reply } }
    public var requests: [URLRequest] { recorded.withLock { $0 } }

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        recorded.withLock { $0.append(request) }
        let path = request.url.map { String($0.path.drop(while: { $0 == "/" })) } ?? ""
        let key = "\(request.httpMethod ?? "GET") \(path)"
        guard let reply = replies.withLock({ $0[key] }) else { throw URLError(.cannotFindHost) }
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
```

### 8.2. `TestSupport/Fakes/` (đã chạy thử)

> **I31a:** một fake một file trong `TestSupport/Fakes/` (cùng `InMemoryKeyValueStore`, `InMemorySecureStore`); `Fixtures` và `ManualSleeper` ở `TestSupport/Helpers/`.

Task thêm repository mới thì thêm fake vào file này (vd. `FakeHeartbeatRepository` ở I14).

```swift
import Core
import Domain
import Foundation

// Fake repository cho test ViewModel / store. MainActor: test (@MainActor) đặt kết quả rồi gọi, không cần await.
// Method async của class MainActor thỏa được requirement async của protocol Sendable.

@MainActor
public final class FakePokemonRepository: PokemonRepository {
    public var pages: [Int: Result<PokemonPage, AppError>] = [:]      // theo offset; thiếu → .notFound
    public var searchResult: Result<SearchOutcome, AppError> = .success(.notFound)
    public var detailResult: Result<Snapshot<PokemonDetail>, AppError> = .failure(.notFound)
    public private(set) var pageCalls: [Int] = []
    public private(set) var searchCalls: [String] = []

    public nonisolated init() {}

    public func page(offset: Int) async throws(AppError) -> PokemonPage {
        pageCalls.append(offset)
        return try (pages[offset] ?? .failure(.notFound)).get()
    }

    public func search(_ query: String) async throws(AppError) -> SearchOutcome {
        searchCalls.append(query)
        return try searchResult.get()
    }

    public func detail(id: Int) async throws(AppError) -> Snapshot<PokemonDetail> { try detailResult.get() }
}

@MainActor
public final class FakeFavouritesRepository: FavouritesRepository {
    public var cachedItems: [FavouritePokemon] = []
    public var fetchResult: Result<[FavouritePokemon], AppError> = .success([])
    public var addError: AppError?
    public var removeError: AppError?
    public private(set) var fetchCount = 0
    public private(set) var added: [Int] = []
    public private(set) var removed: [Int] = []
    public private(set) var clearCount = 0

    public nonisolated init() {}

    public func cached() async throws(AppError) -> [FavouritePokemon] { cachedItems }

    public func fetch() async throws(AppError) -> [FavouritePokemon] {
        fetchCount += 1
        await Task.yield()                  // để test thấy được trạng thái "đang sync"
        return try fetchResult.get()
    }

    public func add(_ pokemon: PokemonSummary, addedAt: Date) async throws(AppError) {
        added.append(pokemon.id)
        if let addError { throw addError }
    }

    public func remove(pokemonId: Int) async throws(AppError) {
        removed.append(pokemonId)
        if let removeError { throw removeError }
    }

    public func clearCache() async { clearCount += 1 }
}

@MainActor
public final class FakeAuthRepository: AuthRepository {
    public nonisolated let initialSession: Session?
    public var currentToken: String?
    public var loginResult: Result<Session, AppError> = .failure(.unknown)
    public var sessionsResult: Result<[DeviceSession], AppError> = .success([])
    public var accountResult: Result<Session, AppError> = .failure(.unknown)
    public private(set) var logoutCount = 0
    public private(set) var clearCount = 0

    public nonisolated init(session: Session? = nil, token: String? = nil) {
        initialSession = session
        currentToken = token
    }

    public nonisolated func storedSession() -> Session? { initialSession }
    public func token() async -> String? { currentToken }

    public func login(googleIdToken: String) async throws(AppError) -> Session {
        let session = try loginResult.get()
        currentToken = "token-\(googleIdToken)"
        return session
    }

    public func logout() async throws(AppError) { logoutCount += 1 }
    public func clearLocal() async { clearCount += 1; currentToken = nil }
    public func refreshAccount() async throws(AppError) -> Session { try accountResult.get() }
    public func sessions() async throws(AppError) -> [DeviceSession] { try sessionsResult.get() }
    public func revokeSession(id: String) async throws(AppError) {}
}

public enum Fixtures {
    public static func summary(_ id: Int, name: String? = nil) -> PokemonSummary {
        let base = "https://dev.pokepoke-khang.duckdns.org/images"
        return PokemonSummary(id: id, name: name ?? "pokemon-\(id)",
                              imageURL: URL(string: "\(base)/artwork/\(id).png") ?? URL(fileURLWithPath: "/"),
                              thumbnailURL: URL(string: "\(base)/thumb/\(id).png") ?? URL(fileURLWithPath: "/"))
    }

    public static func summaries(_ ids: ClosedRange<Int>) -> [PokemonSummary] { ids.map { summary($0) } }

    public static func session(_ userId: String = "u1") -> Session {
        Session(userId: userId, email: "ash@example.com", displayName: "Ash", loggedInAt: Date(timeIntervalSince1970: 0))
    }

    public static func favourite(_ id: Int, at seconds: TimeInterval = 0) -> FavouritePokemon {
        FavouritePokemon(pokemon: summary(id), addedAt: Date(timeIntervalSince1970: seconds))
    }
}
```

### 8.3. `TestSupport/Helpers/CallCounter.swift`, `CallRecorder.swift` (đã chạy thử)

```swift
import Synchronization

/// Đếm số lần gọi, dùng được trong closure `@Sendable`.
/// Đặt ở TestSupport (không MainActor). Nếu khai báo class này trong test target có defaultIsolation(MainActor),
/// closure @Sendable sẽ báo "main actor-isolated ... cannot be called from outside of the actor".
public final class CallCounter: Sendable {
    private let count = Mutex(0)
    public init() {}
    public var value: Int { count.withLock { $0 } }
    public func increment() { count.withLock { $0 += 1 } }
}

/// Ghi lại tham số của các lần gọi.
public final class CallRecorder<Value: Sendable>: Sendable {
    private let calls = Mutex<[Value]>([])
    public init() {}
    public var values: [Value] { calls.withLock { $0 } }
    public func record(_ value: Value) { calls.withLock { $0.append(value) } }
}
```

## 9. `AppShell/Container/AppContainer.swift` (đã chạy thử)

> **I31a:** `AppContainer*.swift` ở `AppShell/Container/`, `DeviceEnvironment` / `NotificationPermission` / `BackgroundTaskRunner` ở `AppShell/System/`, wrapper giữ ViewModel ở `AppShell/Screens/`, trang nhúng ở `Embedded/Shared/`, `AdaptiveSplit` / nút chatbot nổi ở `DesignSystem/Components/` (I31d).
>
> **I31f:** không còn `AppShell/Screens/` (View của feature tự giữ ViewModel). `Container/`: `AppContainer.swift` (dựng, nối, giữ object), `+Live`, `+ViewModels` (`make…ViewModel`, hội thoại chatbot đang mở), `Repositories.swift`; `Lifecycle/`: `AppLifecycle`, `LinkOpener`; `CrossPlatform/AppContainer+Rewards.swift` (I31h; màn toàn màn hình là `EmbeddedPageScreen` ở `Embedded/Shared`). `AppContainer.init` là `internal`, nhận `repositories:`. Test thêm repository mới chỉ sửa `makeContainer` (`Container/MakeContainer.swift`).
>
> **I31i:** bốn relay (`UnauthorizedRelay`, `TokenRefreshRelay`, `UpdateRequiredRelay`, `FeatureDisabledRelay`) gộp thành `HTTPClientHandlers` (bốn `DeferredHandler`, gắn hàm thật ở `connect(to:)`) trong `Container/`; code mẫu và các mục bên dưới còn tên cũ thì hiểu theo tên này. `AppClock` / `SystemClock` đã bỏ (không ai dùng).

> **I18: đã tách thành** `AppContainer.swift` (class + init + factory), `AppContainer+Live.swift` (`static func live`, `UITestNotificationPermission` cho `-uitest-reset`), `Relays.swift` (`UnauthorizedRelay`, `TokenRefreshRelay`), `DeviceEnvironment.swift`. `AppContainer.init` không còn giá trị mặc định cho `notificationPermission` / `heartbeatRepository` (`NoHeartbeatRepository` đã xoá, `NoNotificationPermission` đổi thành `UITestNotificationPermission`): test truyền fake rõ ràng.

`RootView` + `AdaptiveSplit`: [navigation.md](navigation.md) §5. Mỗi task nối feature mới thêm vào đây: ViewModel của tab gốc là `lazy var` (giữ suốt app); ViewModel của màn push (Details, Sessions) tạo mới bằng hàm `makeXxxViewModel(...)`.

```swift
import AppData
import AppState
import Core
import Domain
import FeatureAuth
import FeatureHome
import FeatureOnboarding
import Foundation
import Localization
import Navigation
import Networking
import SwiftData
import Synchronization
import UIKit

/// Composition root: dựng mọi object bằng tay, giữ các object sống suốt app (store, router, ViewModel của tab).
@MainActor
public final class AppContainer {
    public let config: AppConfig
    public let settings: AppSettings
    public let router: Router
    public let favourites: FavouritesStore
    public let session: SessionStore
    let pokemon: any PokemonRepository
    let google: any GoogleSignInProviding

    /// ViewModel của tab gốc: tạo một lần, giữ vị trí cuộn / dữ liệu khi đổi tab.
    public private(set) lazy var home = HomeViewModel(repository: pokemon, router: router)

    /// Test dựng container với fake.
    public init(config: AppConfig, settings: AppSettings, pokemon: any PokemonRepository,
                favouritesRepository: any FavouritesRepository, auth: any AuthRepository,
                google: any GoogleSignInProviding) {
        self.config = config
        self.settings = settings
        self.pokemon = pokemon
        self.google = google
        let favourites = FavouritesStore(repository: favouritesRepository)
        let session = SessionStore(auth: auth, favourites: favourites)
        self.favourites = favourites
        self.session = session
        router = Router(isLoggedIn: { session.isLoggedIn }, isOnboardingCompleted: { settings.onboardingCompleted })
    }

    /// App target gọi. `wrapTransport`: debug tool bọc transport để ghi network log (Dev / QA).
    public static func live(
        google: any GoogleSignInProviding,
        arguments: [String] = ProcessInfo.processInfo.arguments,
        wrapTransport: @MainActor (any HTTPTransport) -> any HTTPTransport = { $0 }
    ) -> AppContainer {
        let config = AppConfig.fromInfoPlist()
        let bundleId = Bundle.main.bundleIdentifier ?? "pokepoke"
        let secure = KeychainStore(service: "\(bundleId).auth")
        let defaults = UserDefaultsStore()
        let resetForUITest = arguments.contains("-uitest-reset")
        if resetForUITest { UserDefaults.standard.removePersistentDomain(forName: bundleId) }
        // Keychain còn lại sau khi gỡ app → lần chạy đầu sau khi cài: xóa (plan.md §7).
        if defaults.string(AppSettings.Keys.installed) == nil {
            try? secure.removeAll()
            defaults.set("true", AppSettings.Keys.installed)
        }
        let database: ModelContainer
        do {
            database = try AppDatabase.makeContainer(inMemory: resetForUITest)
        } catch {
            preconditionFailure("Không tạo được SwiftData store: \(error)")
        }
        let tokens = TokenStore(secure: secure)
        let unauthorized = UnauthorizedRelay()
        let deviceName = ClientHeaders.deviceName(model: UIDevice.current.model)
        let client = HTTPClient(
            baseURL: config.baseURL,
            transport: wrapTransport(URLSessionTransport()),
            headers: { ClientHeaders.make(language: L10n.language, deviceName: deviceName) },
            token: { tokens.current },
            onUnauthorized: { token in await unauthorized.notify(token) }
        )
        let container = AppContainer(
            config: config,
            settings: AppSettings(store: defaults),
            pokemon: PokemonRepositoryImpl(client: client, container: database),
            favouritesRepository: FavouritesRepositoryImpl(client: client, container: database),
            auth: AuthRepositoryImpl(client: client, secure: secure, tokens: tokens),
            google: google
        )
        let session = container.session
        unauthorized.set { token in await session.handleUnauthorized(token: token) }
        return container
    }

    /// RootView `.task`: việc lúc khởi động.
    func start() async { await session.start() }

    func makeOnboardingViewModel() -> OnboardingViewModel { OnboardingViewModel(settings: settings, router: router) }
    func makeLoginViewModel() -> LoginViewModel { LoginViewModel(session: session, google: google, router: router) }

    /// URL từ `.onOpenURL` (deeplink) hoặc notification.
    public func open(_ url: URL) {
        if google.handle(url) { return }                 // callback đăng nhập Google, không phải deeplink
        guard let link = DeepLinkParser.parse(url, scheme: config.deeplinkScheme),
              let destination = DeepLinkParser.destination(for: link) else { return }
        router.open(destination)
    }

    /// Payload notification hợp lệ → "<scheme>://pokemon/<id>" qua đường deeplink.
    public func openNotification(_ fields: [String: String]) {
        guard let id = RandomPokemonPush.pokemonId(from: fields),
              let url = DeepLinkParser.pokemonURL(id: id, scheme: config.deeplinkScheme) else { return }
        open(url)
    }
}

/// HTTPClient được tạo trước SessionStore → chuyển tiếp 401 qua hộp này.
final class UnauthorizedRelay: Sendable {
    private let handler = Mutex<(@Sendable (String) async -> Void)?>(nil)
    func set(_ handler: @escaping @Sendable (String) async -> Void) { self.handler.withLock { $0 = handler } }
    func notify(_ token: String) async { await handler.withLock { $0 }?(token) }
}
```

Test mẫu (đã chạy thử):

```swift
import Core
import Foundation
import Navigation
import Testing
import TestSupport
@testable import AppShell
import FeatureAuth

struct NoGoogle: GoogleSignInProviding {
    func idToken() async -> GoogleIdTokenResult { .failed }
    func handle(_ url: URL) -> Bool { url.scheme == "com.googleusercontent.apps.test" }
}

@MainActor
func makeContainer(onboarded: Bool, loggedIn: Bool) throws -> AppContainer {
    let store = InMemoryKeyValueStore(onboarded ? ["onboarding.completed": "true"] : [:])
    let config = AppConfig(envName: "dev", baseURL: try #require(URL(string: "https://dev.pokepoke-khang.duckdns.org/")),
                           deeplinkScheme: "pokepoke-dev", googleIOSClientID: nil, googleServerClientID: "web",
                           appVersion: "0.1.0", buildNumber: 1)
    return AppContainer(config: config, settings: AppSettings(store: store), pokemon: FakePokemonRepository(),
                        favouritesRepository: FakeFavouritesRepository(),
                        auth: FakeAuthRepository(session: loggedIn ? Fixtures.session() : nil), google: NoGoogle())
}

@Test("cold-start deeplink to a Pokémon: onboarding, then login, then details")
@MainActor func coldStart() throws {
    let container = try makeContainer(onboarded: false, loggedIn: false)
    container.open(try #require(URL(string: "pokepoke-dev://pokemon/25")))
    #expect(!container.router.isLoginPresented)                // chờ onboarding
    container.makeOnboardingViewModel().finish()
    #expect(container.router.isLoginPresented)
    #expect(container.router.homePath.isEmpty)
}

@Test("notification payload opens details when logged in, wrong type is ignored")
@MainActor func notification() throws {
    let container = try makeContainer(onboarded: true, loggedIn: true)
    container.openNotification(["type": "other", "pokemonId": "25"])
    #expect(container.router.homePath.isEmpty)
    container.openNotification(["type": "random_pokemon", "pokemonId": "25"])
    #expect(container.router.homePath == [.details(pokemonId: 25)])
}
```

## 10. App target

### 10.1. `App/PokePokeApp.swift` (đã chạy thử)

```swift
import AppShell
import Core
import SwiftUI
import UserNotifications

@main
struct PokePokeApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            RootView(container: appDelegate.container, makeRewardsPage: RewardsHosting.makePage)  // RootView.onOpenURL → AppContainer.open (Google trước, rồi deeplink)
            #if DEBUGTOOL
                .onAppear { DebugTool.install(appDelegate.container) }   // con bọ (Dev / QA)
            #endif
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    let container: AppContainer = {
        let config = AppConfig.fromInfoPlist()
        let google = GoogleSignInTokenSource(clientID: config.googleIOSClientID, serverClientID: config.googleServerClientID)
        #if DEBUGTOOL
        // UI test: backend giả (chỉ khi có -uitest-stub-network), rồi debug tool ghi network log (Dev / QA).
        return AppContainer.live(google: google, wrapTransport: { DebugTool.wrap(UITestNetworkStub.wrap($0)) })
        #else
        return AppContainer.live(google: google, wrapTransport: UITestNetworkStub.wrap)
        #endif
    }()

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self   // phải đặt trước khi hàm này return (bấm notification lúc app tắt)
        return true
    }

    // Dùng bản completion handler, không dùng bản `async`: bản `nonisolated async` để Swift gọi completion
    // từ thread nền → UIKit crash "Call must be made on main thread" khi bấm banner (I13, đã gặp).

    /// App đang mở vẫn hiện banner.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    /// Bấm notification. userInfo không Sendable → lọc ra [String: String] rồi mới sang MainActor.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        var fields: [String: String] = [:]
        for (key, value) in response.notification.request.content.userInfo {
            if let key = key as? String, let value = value as? String { fields[key] = value }
        }
        Task { @MainActor in self.container.openNotification(fields) }
        completionHandler()
    }
}
```

### 10.2. `App/GoogleSignInTokenSource.swift` (đã chạy thử)

```swift
import FeatureAuth
import GoogleSignIn
import UIKit

/// Lấy Google ID token bằng GoogleSignIn SDK. clientID = GOOGLE_IOS_CLIENT_ID, serverClientID = GOOGLE_SERVER_CLIENT_ID
/// (Web client ID): SDK gửi serverClientID làm "audience" nên ID token có aud = Web client ID — backend đã chấp nhận.
/// Chưa có GOOGLE_IOS_CLIENT_ID (trước task I10) → luôn `.failed`.
struct GoogleSignInTokenSource: GoogleSignInProviding {
    let isConfigured: Bool

    @MainActor init(clientID: String?, serverClientID: String) {
        isConfigured = clientID != nil
        if let clientID {
            GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID, serverClientID: serverClientID)
        }
    }

    /// Không throw. Huỷ → .cancelled; mọi lỗi khác / không có token → .failed.
    @MainActor func idToken() async -> GoogleIdTokenResult {
        guard isConfigured, let root = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene }).first?.keyWindow?.rootViewController else { return .failed }
        // Sheet Login đang mở trên root → trình bày từ view controller trên cùng.
        var top = root
        while let presented = top.presentedViewController { top = presented }
        do {
            let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: top)
            guard let token = result.user.idToken?.tokenString else { return .failed }
            return .token(token)
        } catch let error as NSError where error.domain == kGIDSignInErrorDomain && error.code == GIDSignInError.canceled.rawValue {
            return .cancelled
        } catch {
            return .failed
        }
    }

    /// Gọi trong `.onOpenURL` TRƯỚC deeplink: true = URL callback của Google (đã xử lý), false = không phải.
    @MainActor func handle(_ url: URL) -> Bool { GIDSignIn.sharedInstance.handle(url) }
}
```

### 10.3. `App/UITestNetworkStub.swift` (đã chạy thử, I06a)

Backend giả cho UI test: UI test không gọi mạng thật (plan.md §9). Bật bằng launch argument `-uitest-stub-network`, chỉ trong bản Debug (`#if DEBUG`); bản Release chỉ còn `wrap` trả lại transport thật. App target import được `Networking` (đi kèm product `AppShell`). Nối vào `AppContainer.live(wrapTransport:)` ở §10.1; khi có debug tool (I15) thì bọc stub trước, `DebugTool.wrap` sau (network log ghi cả request tới backend giả).

```swift
import Foundation
import Networking

/// Backend giả cho UI test (plan.md §9: UI test không gọi mạng thật). Chỉ bật khi app chạy với
/// launch argument `-uitest-stub-network` trong bản Debug; bản Release không có code giả.
enum UITestNetworkStub {
    static let argument = "-uitest-stub-network"

    @MainActor
    static func wrap(_ transport: any HTTPTransport) -> any HTTPTransport {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains(argument) { return StubTransport() }
        #endif
        return transport
    }
}

#if DEBUG
/// 60 Pokémon (id 1...60): `GET v1/pokemon` phân trang theo offset / limit; `GET v1/pokemon/search`:
/// "pikahcu" / "pikachu" → Pikachu, chữ khác → rỗng. Request khác → 404. Ảnh trỏ localhost → lỗi ngay,
/// card hiện ảnh giữ chỗ (không ra mạng).
struct StubTransport: HTTPTransport {
    static let total = 60
    static let names = [1: "bulbasaur", 4: "charmander", 7: "squirtle", 25: "pikachu"]

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let url = request.url ?? URL(fileURLWithPath: "/")
        let query = Dictionary(
            (URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []).map { ($0.name, $0.value ?? "") },
            uniquingKeysWith: { first, _ in first }
        )
        let body: String
        let status: Int
        if url.path.hasSuffix("/v1/pokemon") {
            let offset = Int(query["offset"] ?? "") ?? 0
            let limit = Int(query["limit"] ?? "") ?? 20
            let ids = offset < Self.total ? Array((offset + 1)...min(offset + limit, Self.total)) : []
            body = #"{"offset":\#(offset),"limit":\#(limit),"total":\#(Self.total),"items":[\#(Self.items(ids))]}"#
            status = 200
        } else if url.path.hasSuffix("/v1/pokemon/search") {
            let ids = ["pikahcu", "pikachu"].contains(query["q"] ?? "") ? [25] : []
            body = #"{"query":"\#(query["q"] ?? "")","items":[\#(Self.items(ids))]}"#
            status = 200
        } else {
            body = #"{"error":{"code":"not_found","message":"stub"}}"#
            status = 404
        }
        guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1",
                                             headerFields: ["Content-Type": "application/json"]) else {
            throw URLError(.badServerResponse)
        }
        return (Data(body.utf8), response)
    }

    private static func items(_ ids: [Int]) -> String {
        ids.map { id in
            let name = names[id] ?? "pokemon-\(id)"
            return #"{"id":\#(id),"name":"\#(name)","imageUrl":"http://127.0.0.1:9/\#(id).png","thumbnailUrl":"http://127.0.0.1:9/\#(id).png","types":["normal"]}"#
        }.joined(separator: ",")
    }
}
#endif
```

### 10.4. `UITests/HomeFlowUITests.swift` (đã chạy thử, I06a)

Mỗi test mở app sạch (`-uitest-reset`) với backend giả. Ghi chú đã gặp khi chạy thử:
- Sau khi bấm Search trên bàn phím, nút "Cancel" của `.searchable` không còn → xóa chữ bằng phím delete (`XCUIKeyboardKey.delete`).
- Card tìm bằng `app.descendants(matching: .any)["pokemon_card_<id>"]` (card là `NavigationLink` / button tùy kích thước).

```swift
import XCTest

/// Luồng chính với backend giả (`-uitest-stub-network`, App/UITestNetworkStub.swift): không cần mạng.
final class HomeFlowUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    /// Mở app sạch (onboarding hiện lại), backend giả; `skipOnboarding` → bấm Skip, chờ màn Home.
    @MainActor
    private func launch(language: String = "en", skipOnboarding: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-uitest-stub-network", "-AppleLanguages", "(\(language))"]
        app.launch()
        if skipOnboarding {
            XCTAssertTrue(app.buttons["onboarding_skip"].waitForExistence(timeout: 10))
            app.buttons["onboarding_skip"].tap()
        }
        return app
    }

    @MainActor
    private func card(_ app: XCUIApplication, _ id: Int) -> XCUIElement {
        app.descendants(matching: .any)["pokemon_card_\(id)"].firstMatch
    }

    @MainActor
    func testOnboardingNextThroughPagesShowsGrid() {
        let app = launch(skipOnboarding: false)
        let next = app.buttons["onboarding_next"]
        XCTAssertTrue(next.waitForExistence(timeout: 10))
        next.tap()                                   // trang 2
        next.tap()                                   // trang 3 (nút thành "Get started")
        next.tap()                                   // xong
        XCTAssertTrue(app.navigationBars["Home"].waitForExistence(timeout: 10))
        XCTAssertTrue(card(app, 1).waitForExistence(timeout: 10))
    }

    @MainActor
    func testScrollLoadsNextPage() {
        let app = launch()
        XCTAssertTrue(card(app, 1).waitForExistence(timeout: 10))
        XCTAssertFalse(card(app, 21).exists)
        for _ in 0..<10 where !card(app, 21).exists { app.swipeUp() }
        XCTAssertTrue(card(app, 21).waitForExistence(timeout: 5))
    }

    @MainActor
    func testSearchWithTypoFindsPikachuAndClearingRestoresList() {
        let app = launch()
        XCTAssertTrue(card(app, 1).waitForExistence(timeout: 10))
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("pikahcu\n")                  // "\n" = bấm Search trên bàn phím
        XCTAssertTrue(card(app, 25).waitForExistence(timeout: 10))
        XCTAssertFalse(card(app, 1).exists)
        field.tap()                                  // xóa hết chữ → quay lại list
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: "pikahcu".count))
        XCTAssertTrue(card(app, 1).waitForExistence(timeout: 10))
    }

    @MainActor
    func testSearchWithoutResultShowsNotFound() {
        let app = launch()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("zzzz\n")
        XCTAssertTrue(app.staticTexts["No Pokémon named \"zzzz\""].waitForExistence(timeout: 10))
    }

    @MainActor
    func testTapCardWhileLoggedOutOpensLoginSheet() {
        let app = launch()
        XCTAssertTrue(card(app, 1).waitForExistence(timeout: 10))
        card(app, 1).tap()
        XCTAssertTrue(app.buttons["auth_google"].waitForExistence(timeout: 5))
        app.buttons["auth_close"].tap()
        XCTAssertFalse(app.buttons["auth_google"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.navigationBars["Home"].exists)
    }

    @MainActor
    func testVietnameseTitle() {
        let app = launch(language: "vi")
        XCTAssertTrue(app.navigationBars["Trang chủ"].waitForExistence(timeout: 10))
    }
}
```

## 11. Access token JWT + refresh token (đặc tả, I17)

Hợp đồng: `../pokepoke-backend/docs/api.md` §2 (`Session`), §4.9, §4.10, §8. Tóm tắt:
- `session` trong `LoginResult` và trong `200` của refresh: `{ accessToken, accessTokenExpiresAt, refreshToken, refreshTokenExpiresAt }`. Access token (JWT, coi là chuỗi mờ) sống 15 phút, gửi qua `Authorization: Bearer`. Refresh token chỉ gửi tới `v1/auth/refresh` và `v1/auth/logout`, **không bao giờ** đi qua Bearer.
- Request có Bearer nhận `401` với `error.code == "token_expired"` → refresh **một lần** rồi gửi lại; `401 unauthorized` (hoặc code khác) → đăng xuất cục bộ như hiện tại.
- `POST v1/auth/refresh {refreshToken}` → `200 { session }` với **refresh token mới** (ghi đè cả hai token). `401` → đăng xuất cục bộ. Lỗi khác (mạng, `429`, `5xx`) → **không** đăng xuất; request ban đầu báo lỗi đó.
- **Một luồng refresh tại một thời điểm**: nhiều request cùng gặp `token_expired` chờ chung một lần refresh. Gửi lại refresh token cũ quá 60 giây sau khi đã xoay → server xóa phiên.
- Logout: `POST v1/auth/logout {refreshToken}`, không Bearer, luôn `204`; client vẫn xóa cục bộ dù lỗi (giữ `SessionStore.logout` như cũ).
- Không refresh chủ động trước khi hết hạn (api.md §8 ghi là tùy chọn): một lần 401 mỗi 15 phút là chấp nhận được, ít code hơn. Lưu `*_expires_at` để dùng sau.

### 11.1. `Networking/HTTPClient.swift` (đổi)

> I18: `TokenRefreshResult` nằm ở `Networking/TokenRefreshResult.swift` (xem §4.1).

```swift
/// Kết quả refresh, AppData trả cho HTTPClient.
public enum TokenRefreshResult: Sendable, Equatable {
    case refreshed(accessToken: String)   // đã có access token mới (do mình refresh, hoặc luồng khác vừa refresh xong)
    case loggedOut                        // refresh bị 401 / không có refresh token → coi như đăng xuất
    case failed(AppError)                 // mạng / 429 / 5xx / Keychain: giữ phiên, request báo lỗi này
}
```

- `init` thêm tham số cuối `refresh: @escaping @Sendable (_ expiredAccessToken: String) async -> TokenRefreshResult = { _ in .loggedOut }` (mặc định giữ các test cũ chạy được).
- `send(_:)` tách thân hiện tại thành `private func send(_ request: HTTPRequest, isRetry: Bool) async throws(AppError) -> Data`. Khi response `401` **và** request đã gửi Bearer (`sentToken != nil`):
  1. `code == "token_expired"` và `!isRetry` → `switch await refresh(sentToken)`:
     - `.refreshed` → `return try await send(request, isRetry: true)` (lần gửi lại đọc token mới qua closure `token()` như bình thường — không truyền token vào).
     - `.loggedOut` → như nhánh 2 (gọi `onUnauthorized`), rồi `throw .server(status: 401, code: "token_expired")`.
     - `.failed(let error)` → `throw error` (không gọi `onUnauthorized`).
  2. Ngược lại (`unauthorized`, code khác, hoặc đã là lần gửi lại) → giữ hành vi cũ: `onUnauthorized(sentToken)` trừ path `v1/heartbeat`, rồi throw `.server(401, code)`.
- Request `sendsToken: false` (`v1/auth/google`, `v1/auth/refresh`, `v1/auth/logout`) không bao giờ refresh, không gọi `onUnauthorized` (đúng như cũ vì `sentToken == nil`).
- Heartbeat: vẫn được refresh (nhánh 1); chỉ không gọi `onUnauthorized` (như cũ).

### 11.2. DTO của `Auth` (đổi)

> I31a: các kiểu mới nằm trong `AppData/Auth/`, mỗi kiểu một file (xem §6.1).

```swift
struct SessionTokensDTO: Decodable, Sendable {
    let accessToken: String
    let accessTokenExpiresAt: Date
    let refreshToken: String
    let refreshTokenExpiresAt: Date
}
struct LoginResultDTO: Decodable, Sendable { let status: String; let session: SessionTokensDTO?; let user: UserDTO? }
struct RefreshResultDTO: Decodable, Sendable { let session: SessionTokensDTO }
struct RefreshTokenBody: Encodable, Sendable { let refreshToken: String }   // dùng cho refresh và logout
```
Bỏ `SessionTokenDTO` cũ.

### 11.3. `AppData/Auth/AuthRepositoryImpl.swift` (đổi)

- `Key`: `accessToken = "access_token"`, `accessTokenExpiresAt = "access_token_expires_at"`, `refreshToken = "refresh_token"`, `refreshTokenExpiresAt = "refresh_token_expires_at"`, cùng `user_id`, `email`, `display_name`, `logged_in_at` như cũ. Bỏ `token`, `expires_at`. Ngày lưu dạng epoch giây (`Double` thành chuỗi) như cũ.
- `TokenStore` giữ cặp `(access: String, refresh: String)?` trong `Mutex`, nạp từ Keychain khi tạo (thiếu một trong hai → `nil`). `public var current: String?` = access token (HTTPClient đọc). Thêm `var refreshToken: String?`, `func set(access:refresh:)`, `func clear()`.
- `storedSession()`: như cũ nhưng cần thêm `refresh_token` có trong Keychain (thiếu → `nil` = chưa đăng nhập). Không chuyển đổi dữ liệu của bản app cũ.
- `login`: decode `LoginResultDTO` mới; ghi Keychain 4 khóa token + `email`, `display_name`, `logged_in_at`, **`user_id` ghi cuối** (như cũ); `tokens.set(access:refresh:)`.
- `public func refreshTokens(expired expiredAccessToken: String) async -> TokenRefreshResult` (không nằm trong protocol Domain — Domain không biết Networking; AppShell gọi thẳng bản cài đặt):
  1. `tokens.current` khác `expiredAccessToken` và không `nil` → luồng khác đã refresh xong → `.refreshed(accessToken: current)`.
  2. Không có `tokens.refreshToken` → `.loggedOut`.
  3. Single-flight qua `actor TokenRefresher` (file mới `AppData/Auth/TokenRefresher.swift`): giữ `Task<TokenRefreshResult, Never>?` đang chạy; lời gọi đến sau khi đang có task thì `await task.value`; xong thì đặt lại `nil`.
  4. Trong task: `POST v1/auth/refresh` (`sendsToken: false`, body `RefreshTokenBody`) as `RefreshResultDTO` → ghi Keychain 4 khóa token (lỗi → `.failed(.storage)`) → `tokens.set` → `.refreshed(accessToken: mới)`. Lỗi `.server(status: 401, _)` → `.loggedOut`. Lỗi khác → `.failed(error)`.
- `logout()`: có `tokens.refreshToken` → `POST v1/auth/logout` (`sendsToken: false`, body `RefreshTokenBody`); không có → bỏ qua (không lỗi).
- `clearLocal()`: `tokens.clear()` + xóa Keychain như cũ.
- `token()` (Domain) vẫn trả access token: `SessionStore.handleUnauthorized(token:)` so với access token hiện tại nên 401 của token cũ (trước refresh) bị bỏ qua — không đổi.

### 11.4. `AppShell/Container/AppContainer.swift` (đổi)

> I18: `TokenRefreshRelay` nằm ở `AppShell/Relays/TokenRefreshRelay.swift`, `live` ở `AppShell/Container/AppContainer+Live.swift` (xem §9).

- Thêm `final class TokenRefreshRelay: Sendable` giống `UnauthorizedRelay` (HTTPClient được tạo trước `AuthRepositoryImpl`): `set(_ handler: @escaping @Sendable (String) async -> TokenRefreshResult)`, `refresh(_ token: String) async -> TokenRefreshResult` (chưa set → `.loggedOut`).
- `live`: tạo relay, truyền `refresh: { await refreshRelay.refresh($0) }` vào `HTTPClient`; tạo `let auth = AuthRepositoryImpl(...)` thành biến riêng rồi `refreshRelay.set { await auth.refreshTokens(expired: $0) }`.

### 11.5. Debug tool (`App/DebugTool/Network/LoggingTransport.swift`)

Body request / response hiển thị trong Network log: giá trị của các field JSON `accessToken`, `refreshToken`, `idToken` (ở mọi độ sâu) thay bằng `DebugText.mask(...)`. Chỉ đổi bản ghi để hiển thị, không đổi dữ liệu gửi / nhận thật. Body không phải JSON → giữ nguyên.

### 11.6. Test

- `NetworkingTests/HTTPClientTests` (FakeTransport + closure đếm):
  - `401 token_expired` → gọi `refresh` đúng 1 lần với token đã gửi → gửi lại 1 lần với token mới (kiểm header `Authorization` của request thứ hai) → trả body của lần gửi lại.
  - Lần gửi lại vẫn `401 token_expired` → không refresh lần hai, gọi `onUnauthorized`, throw `.server(401, "token_expired")`.
  - `refresh` trả `.loggedOut` → `onUnauthorized` được gọi, throw `.server(401, ...)`.
  - `refresh` trả `.failed(.noConnection)` → throw `.noConnection`, **không** gọi `onUnauthorized`.
  - `401 unauthorized` → không gọi `refresh`, gọi `onUnauthorized` (như cũ).
  - Request `sendsToken: false` nhận `401 token_expired` → không refresh, không `onUnauthorized`.
  - `v1/heartbeat` `401 token_expired` + `.loggedOut` → không `onUnauthorized`.
- `AppDataTests/AuthRepositoryTests` (FakeTransport + `InMemorySecureStore`):
  - Login: decode `session` mới, Keychain có đủ 4 khóa token + user, `TokenStore.current` = access token; fixture JSON đúng api.md §2.
  - `storedSession()` thiếu `refresh_token` → `nil`.
  - Refresh thành công: body gửi đi `{"refreshToken": ...}`, không có header `Authorization`; ghi đè cả hai token trong Keychain và `TokenStore`.
  - Hai lời gọi `refreshTokens` chồng nhau → đúng **một** `POST v1/auth/refresh`, cả hai nhận cùng `.refreshed`.
  - `expired` khác token hiện tại → `.refreshed(current)` không gọi mạng.
  - Refresh `401` → `.loggedOut`; refresh lỗi mạng → `.failed(.noConnection)`, token cũ còn nguyên.
  - Logout gửi `{"refreshToken": ...}` không Bearer.
- `AppTests/DebugToolTests`: body có `accessToken` / `refreshToken` / `idToken` lồng nhau bị che; body không phải JSON giữ nguyên.

---

## 12. Cổng phiên bản app (đặc tả, I21)

Hợp đồng server: api.md §12. Khác với code mẫu các mục trên:

| Chỗ | Nội dung |
|---|---|
| `Core/AppVersion` | `init?(_ text)`: `MAJOR.MINOR.PATCH` (+ `-hậu_tố` / `+build`), ≤ 64 ký tự; `Comparable` theo ba số. Sai → nil → không chặn |
| `AppCommon/ClientHeaders.make(language:deviceName:appVersion:)` | thêm `X-App-Platform: ios`, `X-App-Version` (= `CFBundleShortVersionString`). Mọi request đi qua `HTTPClient` nên có đủ (cả refresh, heartbeat) |
| `Networking/HTTPClient.init` | thêm `onUpdateRequired: (URL?) async -> Void`; gọi khi `426` + `error.code == "update_required"`, rồi vẫn throw `.server(426, "update_required")`. Không retry, không gọi `onUnauthorized` |
| `AppCommon/UpdateURL.parse` | chỉ nhận `https://` |
| `Domain` | `AppUpdateInfo(minVersion:latestVersion:updateURL:)`, `AppConfigRepository.updateInfo()` |
| `AppData/AppConfigRepositoryImpl` | `GET v1/app-config?platform=ios`, không token, không cache riêng |
| `AppState/AppUpdateStore` | `status`: `upToDate` / `available` / `required`; `check()` (lỗi bỏ qua), `requireUpdate(updateURL:)`, `dismissBanner()`, `showsBanner`. `required` không bị gỡ tới khi mở lại app |
| `AppShell` | `AppContainer.update`, `checkForUpdate()`, `init(..., appConfigRepository:)`; `UpdateRequiredRelay` nối 426 vào store. `RootView`: `required` → thay cả cây view bằng `UpdateRequiredView`; `showsBanner` → `UpdateAvailableBanner` phía trên `TabView` |
| `DesignSystem/Components/UpdateRequiredView.swift`, `UpdateAvailableBanner.swift` | `UpdateRequiredView(updateURL:)`, `UpdateAvailableBanner(updateURL:dismiss:)` |

UI test: `UITestNetworkStub` nhận thêm `-uitest-update-required` / `-uitest-update-available` (chỉ Debug).

---

## 13. Tính năng bật/tắt (đặc tả, I22)

Hợp đồng server: api.md §13. Khác với code mẫu các mục trên:

| Chỗ | Nội dung |
|---|---|
| `Domain/…/AppFeature` | enum, `rawValue` = key của `GET v1/features` |
| `AppCommon/ClientHeaders.make` | thêm tham số `installationId` → header `X-Installation-Id` (cùng giá trị heartbeat: `HeartbeatRepositoryImpl.installationId(in:)`) |
| `Networking/HTTPClient.init` | thêm `onFeatureDisabled: (String?) async -> Void`; gọi khi `403` + `error.code == "feature_disabled"` (tham số = `error.feature`), rồi vẫn throw |
| `Domain` | `FeatureFlagsRepository`: `fetch()`, `cached()` / `save(_:)`, `overrides()` / `saveOverrides(_:)` |
| `AppData/FeatureFlagsRepositoryImpl` | `GET v1/features`; UserDefaults `feature_flags.values`, `feature_flags.overrides` (JSON) |
| `AppState/FeatureFlagsStore` | `isEnabled(_:)` (cờ ép > server > tắt), `refresh()`, `refreshIfStale()` (5 phút), `reload()`, `disable(key:)`, `waitForPendingLoad(timeout:)`, `setOverride(_:for:)`, `onChange` |
| `AppState/SessionStore` | `onUserChange`: gọi khi đăng nhập / đăng xuất / 401 → `reload()` |
| `Navigation` | `Route.feature`; `Router.isFeaturePausedPresented`, `featuresChanged()`; `init` thêm `isFeatureEnabled`, `waitForFeatures`, `featureOfRoute` (có giá trị mặc định) |
| `AppShell` | `AppContainer.featureFlags`, `init(..., featureFlagsRepository:)`; `FeatureDisabledRelay`; `RootView` tải lúc mở app, khi foreground, alert `featureflag_paused` |

## 14. Credit (đặc tả, I23)

Hợp đồng server: api.md §14.

| Chỗ | Nội dung |
|---|---|
| `Domain` | `CreditEntry`, `CreditPage`, `CreditReason` (lạ → `.other`); `CreditRepository`: `balance()`, `entries(cursor:)`, `savedBalance(userId:)`, `saveBalance(_:userId:)`, `clearSavedBalance()` |
| `AppData/CreditRepositoryImpl` | `GET v1/me/credit`, `GET v1/me/credit/entries?limit=20&cursor=`; UserDefaults `credit.balance` (JSON, kèm userId) |
| `AppState/CreditStore` | `balance`, `isStale`, `refresh()`, `userChanged()`; tính năng khác: lấy `ticket()` **trước** request, rồi `update(balance: creditBalance, ticket:)` |
| `FeatureCredit` | `CreditHistoryViewModel` (`phase`, `items`, `load()`, `loadMore()`, `retryLoadMore()`) + `CreditHistoryView` |
| `FeatureMe` | hàng Credit khi đã đăng nhập và cờ `credit_balance` bật |
| `Navigation` | `Route.creditHistory`; `me/credit`; `Router.signedOut()` gỡ màn này khỏi mọi tab. Route bị tạm dừng ngay sau đăng nhập: alert hiện khi sheet Login đã đóng (`loginDismissed()` từ `onDismiss`) |
| `Networking` | query: "+" gửi thành `%2B` để cursor tới server nguyên văn |

## 15. Sự kiện (đặc tả, I24)

Hợp đồng server: api.md §15.

| Chỗ | Nội dung |
|---|---|
| `Core` | `AppScreen` (`rawValue` = `screen` của api.md §15.3); `UsageSessionID` (hộp `Mutex` chứa id phiên, `EventTracker` ghi, header đọc) |
| `Domain` | `UsageEvent`, `UsageEventName`; `EventRepository`: `add(_:capacity:)`, `pending()`, `delete(ids:)`, `clear()`, `batch(from:)`, `send(_:authorized:)`, `isSharingDisabled()` / `setSharingDisabled(_:)` |
| `AppData` | `@Model CachedEvent` (cùng store SwiftData với cache), `@ModelActor EventCache`, `EventRepositoryImpl`: `POST v1/events`, tối đa 30 sự kiện và 16 KB; `authorized: false` = `sendsToken: false`; UserDefaults `analytics.sharing_disabled` |
| `AppCommon/ClientHeaders.make` | thêm `sessionId` → `X-Session-Id`; nil thì không có header. `POST v1/auth/google` mang cả `X-Installation-Id` và `X-Session-Id` như mọi request |
| `AppState/EventTracker` | tạo = khởi động (phiên mới, `app_opened`); `screenViewed`, `pushOpened`, `startSession()`, `enterBackground()` / `enterForeground()`, `availabilityChanged()`, `setSharing(_:)`, `flush()`, `runPeriodicSend()`; `Availability`: `on`, `unknown` (ghi, chưa gửi), `off` (xóa, ngừng ghi) |
| `AppState/FeatureFlagsStore` | thêm `isUnknown(_:)` |
| `Navigation` | `VisibleScreen`, `Router.visibleScreen` (onboarding > sheet Login > route trên cùng của tab đang chọn) |
| `AppShell` | `AppContainer.events`, `screenChanged(_:)` (bỏ lần lặp), `enterBackground()`; `BackgroundTaskRunner` (`beginBackgroundTask`); `RootView`: ghi màn, gửi 30 giây khi `.active`, gửi khi `.background`; `openNotification` ghi `push_opened` |
| `FeatureMe` | công tắc `me_share_usage` |
| App | `PrivacyInfo.xcprivacy`: `ProductInteraction`, `DeviceID`, `UserID` (liên kết user, không tracking, Analytics + AppFunctionality) |


## 16. Tab Explore (đặc tả, I26a)

| Chỗ | Nội dung |
|---|---|
| `Domain/…/AppScreen` | thêm `explore` |
| `Navigation` | `AppTab.explore` (thứ tự: home, explore, favourite, me), `Router.explorePath`, `init(..., isTabAvailable:)` (mặc định mọi tab); deeplink `explore` |
| `FeatureExplore` | `ExploreCard` (`id`, `route`, `systemImage`, `isVisible(isEnabled:)`, `all`), `ExploreViewModel` (`cards`, `isVisible`, `showsLoginHint`, `open(_:)`), `ExploreView` |
| `AppShell` | `AppContainer.explore`, `init(..., exploreCards: = ExploreCard.all)`; `RootView` chỉ dựng tab khi `explore.isVisible` |

Thêm một lối vào (I27, I29): `Route` mới (`requiresLogin`, `feature`, tên màn, `destination` ở `RootView`, `signedOut()` nếu có dữ liệu user) + **một dòng** trong `ExploreCard.all`.

## 17. Quiz (đặc tả, I27)

Hợp đồng server: api.md §16.

| Chỗ | Nội dung |
|---|---|
| `Domain/…/AppScreen` | thêm `quiz` |
| `Domain` | `Quiz`, `QuizOption`, `QuizDaily`, `QuizBatch`, `QuizEmptyReason`, `QuizVerdict` (lạ → `.unknown`), `QuizAnswer`, `QuizAnswerOutcome` (`answered`, `unavailable`, `dailyLimit(resetsAt:)`); `QuizRepository`: `random()`, `answer(quizId:optionId:)` |
| `AppData/QuizRepositoryImpl` | `GET v1/quizzes/random?limit=10`, `POST v1/quizzes/{id}/answer` (dùng `sendRaw` để đọc `resetsAt`); `404`, `409 quiz_already_answered`, `400 invalid_parameter` → `.unavailable`; `409 quiz_daily_limit` → `.dailyLimit` |
| `FeatureQuiz` | `QuizViewModel` (`phase`, `quiz`, `daily`, `attemptsLeft`, `wrongOptionIds`, `sendError`, `failedOptionId`, `balance`; `start()`, `load()`, `choose(_:)`, `retry()`, `next()`, `waitForReset()`, `showPokemon()`) + `QuizView` |
| `Navigation` | `Route.quiz` (cần đăng nhập, cờ `quiz`); deeplink `quiz` → tab Explore + `[.quiz]`; `Router.signedOut()` gỡ màn này |
| `FeatureExplore` | `ExploreCard.all` có thẻ `quiz` |
| `AppShell` | `AppContainer.init(..., quizRepository:)`, `makeQuizViewModel()`; `RootView.QuizScreen` |

## 18. Chatbot (đặc tả, I28)

Hợp đồng server: api.md §17.

| Chỗ | Nội dung |
|---|---|
| `Domain/…/AppScreen` | thêm `chatbot` |
| `Domain` | `ChatbotBubble` (`text`, `image`, `pokemonCard`, `pokemonList`, `stats`, `evolutionChain`, `compare`, `unknown`; `spokenText`), `ChatbotPokemon`, `ChatbotCompareSide`, `ChatbotAction`, `ChatbotIntro`, `ChatbotReply`; `ChatbotRepository`: `intro()`, `send(messageId:text:context:)` |
| `AppData/ChatbotRepositoryImpl` | `GET v1/chatbot/intro`, `POST v1/chatbot`; bubble giải mã từng cái, không throw; action lạ bị bỏ |
| `FeatureChatbot` | `ChatbotViewModel` (`phase`, `messages`, `suggestions`, `draft`, `canSend`, `isSending`, `sendError`, `resendableRow`, `balance`; `start()`, `load()`, `send()`, `send(suggestion:)`, `retry()`, `resend()`, `visibleActions(_:)`, `openQuiz()`, `showPokemon(_:)`), `ChatbotView`, `ChatbotButton` |
| `Navigation` | `Route.chatbot` (cần đăng nhập, cờ `chatbot`); deeplink `chatbot` → tab Home + `[.chatbot]`; `Router.signedOut()` gỡ màn này |
| `AppShell` | `AppContainer.init(..., chatbotRepository:)`, `showsChatbotButton(in:)`, `currentChatbotViewModel()`, `isChatbotOpen`, `chatbotOpenChanged()`; `RootView.ChatbotScreen`, `ChatbotButtonPlacement` |
| `App/DebugTool` | `BugPlacement.chatbotReserve`: con bọ mép phải không xuống vùng nút chatbot |

## 19. Nạp credit và lịch sử giao dịch (đặc tả, I31)

Hợp đồng server: api.md §19.1, §19.2, §19.4.

| Chỗ | Nội dung |
|---|---|
| `Domain/…/AppScreen` | thêm `transactions` (I37 bỏ `store`; I44: trang Credit ghi `credit`, trang lịch sử ghi `credit_history`) |
| `Domain` | `CreditPack`, `PaymentCatalog`, `Payment`, `PaymentStatus` (`isFinal`), `PaymentFailure`, `PaymentCheckout`, `PaymentSuccess`, `PendingPayment`, `PaymentTransaction` (`creditChange`), `TransactionKind`, `TransactionPage`; `PaymentRepository` |
| `PaymentData/PaymentRepositoryImpl` | `GET v1/payments/products`, `POST v1/payments/orders`, `GET v1/payments/orders/{id}`, `GET v1/payments/transactions`; thanh toán đang chờ ở UserDefaults (`payment.payment`) |
| `PaymentDomain/PaymentStore` | `pending`, `processing`, `result` (`PaymentSuccess`), `purchaseFailure`, `checkout`, `canPurchase`, `finishedPlanPayments`; `purchase(productId:credits:)`, `retryPurchase(_:)`, `dismissResult()`, `dismissFailure()`, `pageClosed()`, `refresh()`, `followProcessing()`, `userChanged()` |
| `FeaturePayment` | `TopUpViewModel` / `TopUpSections` (I37), `CheckoutView` (SFSafariViewController), `TransactionsViewModel` / `TransactionsView` |
| `Navigation` | `Route.credit` (I37; cần đăng nhập, cờ `credit_balance` hoặc `topup`), `Route.transactions` (cần đăng nhập, không cờ); deeplink `me/credit` → tab Me + `[.credit]`; `Router.signedOut()` gỡ cả hai |
| `AppShell` | `AppContainer.init(..., repositories:, paymentSleep:)`, `payments`, `makePaymentViewModel()`, `makeTransactionsViewModel()`; `RootView` giữ sheet thanh toán |

I44 thêm: `Route.creditHistory` (cần đăng nhập, cờ `credit_balance`; `signedOut()` gỡ), `ScreenName.credit`; `FeatureCredit`: `CreditHistoryViewModel` / `CreditHistoryView` (`CreditViewModel` chỉ còn số dư); `TransactionFilter`, `PaymentRepository.transactions(type:cursor:)`; `AppContainer.makeCreditHistoryViewModel()`, `makeTransactionsViewModel(filter:)`.

I32 thêm: `PaymentCatalog.plans` / `.benefits` (`SubscriptionPlan`, `PlanBenefit`); `PaymentRepository.subscription()`, `cancelSubscription()`, `resumeSubscription()`, `changePlan(to:)` trả `Subscription?`; mua gói qua `PaymentStore.purchase(productId:)` (`409 subscription_exists` đến ở `purchaseFailure`, `canRetry == false`, `dismissFailure()`); `Route.subscription` (cờ `subscription`, deeplink `store/subscription`), `ScreenName.subscription`; `AppContainer.makeSubscriptionViewModel()`.

I33 thêm: feature `Appearance` (`AppearanceDomain`: `Appearance`, `AppearanceSelection`, `AppearanceOption`, `AppearanceUpdateOutcome`, `AppearanceRepository`, `AppearanceStore`; `AppearanceData`; `FeatureAppearance`); `Route.appearance`, `ScreenName.appearance`; `DesignSystem`: `PokeTheme` + `\.pokeTheme` (thay `PokeColor.primary` / `onPrimary` / `primaryContainer`), `AvatarFrame`, `AvatarView`; `PaymentStore.onPlanPayment`; `SubscriptionViewModel(planChanged:)`; `RewardsPageFactory` thêm `themeId`.

I51: `RewardsPageFactory` / `CollectionPageFactory` nhận `PokeTheme` thay `themeId`; `EmbeddedPage` thêm `apply(PokeTheme)` (`EmbeddedPageView` gọi từ `\.pokeTheme`); `EmbeddedShared` phụ thuộc thêm `DesignSystem` và có `EmbeddedPalette(theme:isDark:)` (12 vai màu `Int32`); `RewardsHost` phụ thuộc thêm `DesignSystem`, `EmbeddedShared`; `CollectionHost` thêm `EmbeddedShared`.

I34 thêm: `AppearanceDomain`: `AppIcon`, `AppIconSwitcher`, `AppIconStore`, `AppearanceStore.confirmed` / `onChange`; `AppShell/System/LiveAppIconSwitcher`; `AppContainer(iconSwitcher:)`.

I35 thêm: feature `InAppMessage` (`InAppMessageDomain`: `InAppMessage`, `InAppMessageHistory`, `InAppMessageLink`, `InAppMessageRepository`, `InAppMessageStore`, `MessagePreferenceStore`; `InAppMessageData`; `FeatureInAppMessage`: `InAppMessageView`); `HTTPErrorRules.onResponse`; `HTTPErrorRules.server(onInAppMessagePending:)`; `HTTPClientHandlers.inAppMessagePending`; `Router.blocksInAppMessage`; `AppShell/System/PresentationProbe`.
