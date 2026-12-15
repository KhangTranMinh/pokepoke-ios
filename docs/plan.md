# Poke Poke iOS — Kế hoạch kỹ thuật

## 1. Công cụ

| Mục | Chọn | Ghi chú |
|---|---|---|
| IDE / SDK | Xcode bản stable mới nhất lúc làm I00 (ghi version vào §1 khi cài) | Chỉ simulator; không cần đăng nhập Apple ID |
| Deployment target | iOS 18.0 | Đủ `@Observable`, `NavigationStack`, String Catalog, Swift Testing |
| Ngôn ngữ | Swift 6, strict concurrency | |
| Sinh project | **XcodeGen** (`project.yml`, cài bằng Homebrew, pin version trong `Brewfile` / `Makefile`) | Không commit `.xcodeproj` → tránh conflict file pbxproj, agent sửa được bằng text |
| Module | Một Swift Package local `Packages/PokePokeKit` nhiều target | Xem §3 |
| Thư viện ngoài | **chỉ** `GoogleSignIn-iOS` (SPM) | Mạng: `URLSession`; ảnh: `AsyncImage` + `URLCache`; cache: SwiftData; session: Keychain (Security framework). Thêm thư viện khác phải ghi decisions.md |
| Test | Swift Testing (unit), XCUITest (luồng chính) | Chạy bằng `xcodebuild test` trên simulator |
| Lệnh | `Makefile`: `make generate`, `make build`, `make test`, `make check` (= generate + build cả 3 cấu hình + test) | |
| CI | GitHub Actions `macos-latest`: `make check` | Từ I01 |

## 2. Kiến trúc (giống Android `layers.md`)

```
View (SwiftUI, stateless, preview được)  ← XxxScreen
  ↑ state / ↓ action
ViewModel (@Observable @MainActor): uiState + onAction(_:)   ← chỉ biết UseCase + Router
  ↓
UseCase (protocol + impl) → AppResult<T>                     ← Domain
  ↓
Repository (protocol ở Domain, impl ở Data) → DataResult<T>  ← chỗ duy nhất bắt lỗi (do/catch)
  ↓
API (URLSession, DTO Codable) · Cache (SwiftData) · Keychain
```

- `DataResult` / `AppResult`: enum `success` / `failure(DataError | AppError)`; lỗi backend map theo `error.code` (api.md §7) sang text đã dịch.
- Text trong UI state là `UiText` (key String Catalog + tham số), resolve ở View.
- Điều hướng: `Router` (`@Observable`) giữ `TabSelection` + `NavigationPath` mỗi tab; `NavRequest` + interceptor onboarding / auth giống Android (deeplinks.md §3).

## 3. Module (target trong `Packages/PokePokeKit`)

| Target | Nội dung |
|---|---|
| `Core` | `AppConfig` (đọc Info.plist), `AppResult` / `DataResult`, `Clock`, logger, Keychain, key-value store (UserDefaults bọc lại) |
| `Network` | `HTTPClient` (URLSession), header chung (`Accept-Language`, `X-Device-Name`, `Authorization`), đọc body lỗi api.md §7, xử lý 401 |
| `Domain` | Model nghiệp vụ, Repository protocol, UseCase |
| `Data` | API + DTO + mapper, SwiftData cache, cài đặt Repository |
| `Localization` | `Localizable.xcstrings` (en, vi), `UiText` |
| `DesignSystem` | Màu, typography, component dùng chung (giống `designsystem.md` của Android ở mức hợp lý) |
| `Feature*` | `FeatureOnboarding`, `FeatureAuth`, `FeatureHome`, `FeatureDetails`, `FeatureFavourite`, `FeatureProfile`, `FeatureNotification`, `FeatureHeartbeat`: mỗi màn `XxxScreen`, `XxxViewModel`, `XxxUiState`, `XxxUiAction` |
| App target `PokePoke` | `@main`, dựng dependency (container đơn giản, không framework DI), Router, deeplink, `UNUserNotificationCenterDelegate` |

Phụ thuộc: Feature → Domain, DesignSystem, Localization, Core; Data → Domain, Network, Core; chỉ App target biết Data.

## 4. Cấu hình môi trường

- `Configs/Dev.xcconfig`, `QA.xcconfig`, `Prod.xcconfig` (commit, **không có bí mật**: client ID OAuth không phải bí mật): `PRODUCT_BUNDLE_IDENTIFIER`, `BASE_URL`, `DEEPLINK_SCHEME`, `GOOGLE_IOS_CLIENT_ID`, `GOOGLE_REVERSED_CLIENT_ID` (URL scheme callback của GoogleSignIn), `GOOGLE_SERVER_CLIENT_ID` (Web client ID, cùng giá trị app Android), `ENV_NAME` (`dev` / `qa` / `prod`).
- Mỗi cấu hình có Debug (và Release để kiểm build). Scheme Xcode: `PokePoke-Dev`, `PokePoke-QA`, `PokePoke-Prod`.
- Ký: simulator không cần team; `CODE_SIGN_IDENTITY = "-"` (Sign to Run Locally). Nếu GoogleSignIn cần quyền Keychain trên simulator thì thêm entitlement `keychain-access-groups` (ký ad-hoc vẫn được) — kiểm ở I06, ghi decisions.

## 5. Notification giả lập (thay push)

- Xin quyền notification sau onboarding, một lần (như Android T26).
- Payload thử (`Tools/push/random-pokemon.apns`, gửi bằng `xcrun simctl push booted com.khangtm.pokepoke.dev Tools/push/random-pokemon.apns`):
  ```json
  { "Simulator Target Bundle": "com.khangtm.pokepoke.dev",
    "aps": { "alert": { "title": "A wild Pokémon appeared!", "body": "Pikachu" }, "sound": "default" },
    "type": "random_pokemon", "pokemonId": "25", "pokemonName": "pikachu" }
  ```
  Trường ngoài `aps` cùng tên với `data` của backend (api.md §10.3), để sau này có APNs thật chỉ cần đổi nguồn tin.
- Bấm notification → `<scheme>://pokemon/{pokemonId}` → luồng deeplink (chưa đăng nhập → Login trước). `type` lạ / `pokemonId` sai → bỏ qua.
- Không đăng ký FCM / APNs.

## 6. Deeplink

Custom scheme theo cấu hình (`CFBundleURLTypes` từ `DEEPLINK_SCHEME`), route giống Android `deeplinks.md` §2: `home`, `favourite`, `me`, `me/sessions` (cần đăng nhập), `pokemon/{id}` (cần đăng nhập). Không làm universal link.
