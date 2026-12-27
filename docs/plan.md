# Poke Poke iOS — Kế hoạch kỹ thuật

> Đọc cùng: [scaffold.md](scaffold.md) (file khung đã chạy thử), [contracts.md](contracts.md) (kiểu / protocol Swift), [navigation.md](navigation.md) (Router, deeplink, notification), [screens.md](screens.md) (từng màn hình), [tasks.md](tasks.md) (thứ tự làm). Thứ tự ưu tiên khi mâu thuẫn: backend `api.md` > `contracts.md` > `navigation.md` > `screens.md` > `plan.md` > `requirements.md` > tài liệu Android.

## 1. Công cụ (đã kiểm trên máy user 2026-12-15)

| Mục | Giá trị | Ghi chú |
|---|---|---|
| Xcode | **27.3** (build 27C47), Swift 6.4.4 | `xcodebuild -version` |
| Simulator runtime | iOS 27.3; máy có `iPhone 17`, `iPhone 18 Pro`, `iPad Pro 11-inch (M5)`... | Makefile tự chọn iPhone đầu tiên (`scripts/simulator.sh`) |
| XcodeGen | 2.49.1 (`brew install xcodegen`) | Sinh `PokePoke.xcodeproj` từ `project.yml`; **không commit** `.xcodeproj` |
| Deployment target | **iOS 18.0** | Đủ `@Observable`, `Tab` của `TabView`, SwiftData `#Predicate` / `@ModelActor`, Swift Testing, `Mutex`, typed throws |
| Ngôn ngữ | Swift 6 language mode (strict concurrency). Package `swift-tools-version: 6.2` | Target UI dùng `.defaultIsolation(MainActor.self)` (scaffold.md §3) |
| Thư viện ngoài | **chỉ** `GoogleSignIn-iOS` **10.1.0** (exact), chỉ App target dùng | Mạng `URLSession`; ảnh `AsyncImage` + `URLCache`; cache **SwiftData**; session Keychain; log `os.Logger`. Thêm thư viện khác = ghi `decisions.md` |
| Test | Swift Testing cho package (`@Test`, `#expect`), XCTest/XCUITest cho UI test | Không gọi mạng thật trong test |
| Lệnh | `make generate`, `make build`, `make test-unit`, `make test-ui`, `make test`, `make check` | scaffold.md §5 |

## 2. Cấu trúc repo

```
pokepoke-ios/
  project.yml                 ← XcodeGen: app target, UI test target, 6 cấu hình, 3 scheme
  Makefile, scripts/simulator.sh
  configs/Dev.xcconfig, QA.xcconfig, Prod.xcconfig
  App/                        ← App target (mỏng): @main, AppDelegate, GoogleSignIn adapter, Info.plist
  App/DebugTool/              ← debug tool (Dev + QA, Prod không biên dịch)
  AppTests/                   ← unit test của App target (debug tool)
  UITests/                    ← XCUITest
  Packages/PokePokeKit/       ← Swift Package local, mọi code còn lại
    Package.swift
    Sources/...                 ← cây thư mục và nhóm: §4.1
    Tests/...                   ← cùng cây với Sources
  scripts/push/*.apns           ← payload notification giả (I13)
  docs/
  .github/workflows/ci.yml
```

## 3. Kiến trúc (theo thói quen iOS, không chép Android)

```
View (SwiftUI) ──gọi hàm──▶ ViewModel (@Observable @MainActor) ──▶ Store (@Observable, <X>Domain) / Repository (protocol, <X>Domain)
       ◀──đọc thuộc tính──                                    ◀── giá trị / throws(AppError) ──  cài đặt ở <X>Data: HTTPClient + SwiftData + Keychain
```

| Tầng | Target | Nội dung | Lỗi |
|---|---|---|---|
| Presentation | `Feature*`, `DesignSystem` | `XxxView` (SwiftUI) + `XxxViewModel` (`@Observable @MainActor`) | ViewModel `do throws(AppError) { } catch { }` rồi đặt thuộc tính (`phase`, `error`...) |
| Domain | `PokemonDomain`, `<X>Domain` | Model (struct, **không `Codable`**), protocol repository. Swift thuần: không SwiftUI / SwiftData / Networking | hàm `async throws(AppError)` |
| Application state | `<X>Domain` (`State/`) | Store dùng chung `@MainActor @Observable` (`SessionStore`, `FavouritesStore`, `HeartbeatScheduler`): logic nghiệp vụ có trạng thái, chỉ biết protocol của Domain | hàm `async throws(AppError)` |
| Data | `PokemonData`, `<X>Data`, `Networking` | DTO, `@Model` SwiftData, `@ModelActor`, cài đặt repository, `HTTPClient` | đổi mọi lỗi hệ thống (URLSession, decode, SwiftData, Keychain) thành `AppError` |
| Composition | `AppShell` + App target | `AppContainer` dựng object bằng tay, `RootView`, `AppLifecycle`, `LinkOpener` (URL / notification) | — |

Luật bắt buộc (checklist §10):

1. **Lỗi = typed throws.** Mọi hàm có thể lỗi ở Domain / Data / ViewModel dùng `async throws(AppError)`. Swift 6 chưa tự suy ra kiểu lỗi của `do` → **luôn viết `do throws(AppError) { ... } catch .cancelled { } catch { self.error = error }`** khi trong `do` chỉ có lời gọi typed. Lời gọi API hệ thống (SwiftData, decode, Keychain) bọc `try await appErrorOf { ... }` hoặc `do { } catch { throw .storage }` — chỉ ở `PokemonData` / `<X>Data` / `Networking`.
2. **`AppError.cancelled` không bao giờ hiện cho người dùng** (rời màn khi đang tải): ViewModel `catch .cancelled { }` bỏ qua.
3. **ViewModel** `@MainActor @Observable final class` (`init` không có tác dụng phụ): thuộc tính `public private(set) var` cho dữ liệu, `public var` chỉ cho thứ View bind (`query`, `error`, `page`); hàm rõ tên (`func refresh() async`, `func open(_:)`) — **không** enum Action, không struct State gộp. Phụ thuộc truyền qua `init`: protocol repository, store, `Router`. Thuộc tính phụ thuộc đánh dấu `@ObservationIgnored`.
4. **View** của màn được push tự giữ ViewModel (`@State private var viewModel`, CLAUDE.md "Màn mới"); View chỉ đọc thuộc tính và gọi hàm của ViewModel (`.task { await vm.loadIfNeeded() }`, `Button { Task { await vm.x() } }`). Phần giao diện lớn tách thành view con **không biết ViewModel** (nhận dữ liệu + closure) để `#Preview` được.
5. **Trạng thái dùng chung** (đăng nhập, favourite) nằm trong store `@Observable @MainActor` ở `<X>Domain/State`; nhiều màn đọc cùng một instance, SwiftUI tự cập nhật. Không `AsyncStream` / `Combine` cho việc này.
6. **Repository** là `struct` / `final class` `Sendable` (hoặc `actor`); offline-first: mạng trước, mất mạng (`.noConnection`) thì đọc cache. `@Model` SwiftData chỉ dùng **bên trong** `@ModelActor` của tầng Data, ra ngoài luôn là struct Domain.
7. Text hiển thị: `L10n.string("key", args...)` (contracts.md §2). Không `Text("literal")` (Xcode sẽ tra trong bundle app — không có chuỗi), không `NSLocalizedString`. Dữ liệu: `Text(verbatim:)` hoặc `Text(stringVariable)`.
8. Không `!`, `try!`, `as!` (trừ test). Không `DispatchQueue`, không `@unchecked Sendable`, không `print` (dùng `Logger` của `os`). Khóa: `Mutex` hoặc `actor`.
9. Model `PokemonDomain` không `Codable`: API đọc bằng DTO, cache ghi bằng `@Model` / record ở tầng Data.
10. Giá trị môi trường (URL, scheme, client ID) chỉ ở `configs/*.xcconfig` → `Info.plist` → `AppConfig`.

### 3.1. Lựa chọn đã chốt (không làm lại)

- **Ưu tiên cách làm chuẩn iOS hơn giống Android** (decisions.md). Chỗ hành vi khác app Android: đổi ngôn ngữ ở Settings của iOS; Login là sheet; xóa favourite bằng vuốt; lỗi một lần hiện bằng alert; iPad có split view.
- **Không tách `api` / `impl`**, không framework DI: `AppContainer` (target `AppShell`) dựng mọi object. Pokémon (nhiều feature dùng) ở target `PokemonDomain` và `PokemonData`; còn lại ở `<X>Domain` / `<X>Data` trong thư mục của feature đó (I31c, I31e).
- **Cache = SwiftData** (`@Model` ở `Data/…/Local/`): Pokémon (`PokemonDatabase`: vị trí trong list + detail dạng JSON, giá trị lẻ), favourite (`FavouriteDatabase`), hàng chờ sự kiện (`AnalyticsDatabase`), mỗi cái một file store. Store là cache: mở lỗi (đổi schema) → xóa tạo lại.
- **Không use case chỉ gọi tiếp**: ViewModel gọi thẳng repository / store. Logic có trạng thái (đăng nhập rồi đồng bộ favourite, favourite lạc quan + hoàn tác, gom request, heartbeat 15 phút) nằm trong store của `<X>Domain`.
- **Không NetworkMonitor**: offline nhận biết qua `URLError` (`AppError.noConnection`).
- **Điều hướng**: `NavigationStack` path cho từng tab trong `Router` (`@Observable`); Onboarding = `fullScreenCover` theo `AppSettings.onboardingCompleted`; Login = `sheet` khi mở route cần đăng nhập; iPad: `NavigationSplitView` cho tab Home / Favourite (navigation.md).
- **Ngôn ngữ**: theo máy hoặc chọn riêng cho app ở **Settings của iOS** (iOS khởi động lại app khi đổi) — không có bộ đổi ngôn ngữ trong app. Tab Me chỉ hiện ngôn ngữ đang dùng + nút mở Settings.
- **Debug tool** (con bọ, network log, storage, deeplink / notification tester) ở Dev + QA, **không có ở Prod**: code trong `App/DebugTool/`, Prod loại khỏi biên dịch — [debugtool.md](debugtool.md). Không Crashlytics, không splash riêng.
- Notification: không tự dựng notification từ data (không có push thật); `simctl push` gửi sẵn `aps.alert`, app chỉ xử lý **bấm** (navigation.md §3).

## 4. Target của `Packages/PokePokeKit`

| Target | Phụ thuộc | Nội dung | Test target |
|---|---|---|---|
| `Types` | — | `AppError`, `appErrorOf`, `AppVersion` | `TypesTests` |
| `Storage` | — | `KeyValueStore` (+`UserDefaultsStore`), `SecureStore` (+`KeychainStore`), `ModelContainer.recreatingIfUnreadable` | `StorageTests` |
| `Localization` | Types | `L10n`, text của `AppError`; **`Resources/Localizable.xcstrings`** | `LocalizationTests` |
| `DesignSystem` | Types, Localization | Màu, kích thước, icon, component (`ChatbotButton`, `AdaptiveSplit`, `ErrorView`, `LoadMoreFooter`, `OfflineBanner`, `.errorAlert`...) | `DesignSystemTests` |
| `Networking` | Types | `HTTPTransport`, `URLSessionTransport`, `HTTPRequest`, `HTTPClient` (`throws(AppError)`), `HTTPErrorRules`, `JSONCoding` | `NetworkingTests` |
| `PokemonDomain` | Types | Model Pokémon, `PokemonFormat`, `Snapshot`, `PokemonRepository` | — |
| `ServerRules` | Networking | Quy ước của server mình: `ClientHeaders`, `HTTPErrorRules.server` (`ServerErrorBody`) | `ServerRulesTests` |
| `PokemonData` (`Business/Pokemon/Data`) | Types, Storage, Networking, Domain | DTO Pokémon, cache Pokémon, `PokemonRepositoryImpl` | `PokemonDataTests` |
| `Navigation` | Types, AnalyticsDomain, FlagDomain | `AppTab`, `Route`, `Router`, `DeepLinkParser`, `RandomPokemonPush` | `NavigationTests` |
| `<X>Domain` | Types + cột "Domain cần" | Model, protocol repository, store | `<X>DomainTests` |
| `<X>Data` | Types, Networking, `<X>Domain` + cột "Data cần" | DTO, cache, cài đặt repository | `<X>DataTests` |
| `Feature<X>` | Types, Localization, DesignSystem, Navigation, `<X>Domain` + cột "Màn cần" | View, ViewModel | `Feature<X>Tests` |
| `EmbeddedShared` (`Embedded/Shared`) | Networking | `EmbeddedPage`, `EmbeddedPageScreen` (màn toàn màn hình cho mọi trang) + view / controller giữ trang nhúng, `RewardsPageActions`, `CollectionPageActions`. Không link framework nào nên `AppShell` dùng được | `EmbeddedSharedTests` |
| `RewardsHost` | Types, Networking, `PokePokeRewards` (binary) | Trang CMP (I25): cầu nối `IosHostApi` qua `HTTPClient`, `RewardsPageViewController`. Target duy nhất link framework ở `Frameworks/`; product riêng, chỉ App target dùng (`App/CrossPlatform/`) | `RewardsHostTests` |
| `CollectionHost` | Types, Networking, DesignSystem, Localization, `PokePokeCollection` (package `Packages/PokePokeCollection`) | Trang Flutter (I30): cầu nối `CollectionHostApi` qua `HTTPClient`, `CollectionPageViewController` (giữ engine, màn lỗi). Product riêng, chỉ App target dùng | `CollectionHostTests` |
| `AppShell` | **tất cả** trừ `RewardsHost`, `CollectionHost` | `AppContainer`, `RootView`, `AppLifecycle`, `LinkOpener` | `AppShellTests` |
| `TestSupport` | Types, Storage, Networking, ServerRules, mọi `<X>Domain` | `FakeTransport`, fake repository, `InMemoryKeyValueStore`, `InMemorySecureStore`, `Fixtures`, `makeBackendClient`, `serverErrorRules`, `serverHeaders` (**chỉ test target được phụ thuộc**) | — |

Target của feature (`Xxx` = `XxxDomain`):

| Feature | Domain cần | Data cần | Màn cần | Nội dung |
|---|---|---|---|---|
| `Auth` | Favourite | Storage | Pokemon, Favourite | `SessionStore`, `AuthRepository`, `TokenStore`; Login, `GoogleSignInProviding` |
| `Favourite` | Pokemon | Pokemon, PokemonData | Pokemon, Auth | `FavouritesStore`, `FavouriteDatabase`; tab Favourite |
| `Credit` | — | Storage | Auth | `CreditStore`; lịch sử credit |
| `Payment` | Credit | Storage | Auth, Credit, Flag | `PaymentStore`; nạp credit, thanh toán, giao dịch |
| `Quiz` | Pokemon | PokemonData | Pokemon, Auth, Credit, Flag | Quiz (trong tab Explore) |
| `Chatbot` | Pokemon | Pokemon, PokemonData | Pokemon, Auth, Credit, Flag | Chatbot |
| `Onboarding` | Storage | (không có) | — | `AppSettings`; Onboarding |
| `Home` | (không có) | (không có) | Pokemon | Home (list + search) |
| `Details` | (không có) | (không có) | Pokemon, Favourite | Details |
| `Explore` | (không có) | (không có) | Auth, Flag | Tab Explore, `ExploreCard` |
| `Me` | (không có) | (không có) | Analytics, Auth, Credit, Flag, Payment | Tab Me, Sessions |
| `Analytics` | — | Storage | (không có) | `EventTracker`, `UsageSessionID`, `ScreenName`, `AnalyticsDatabase` |
| `Flag` | — | Storage | (không có) | `FeatureFlagsStore`, `AppFeature` |
| `AppUpdate` | — | — | (không có) | `AppUpdateStore`, `UpdateURL` |
| `Heartbeat` | — | Storage | (không có) | `HeartbeatScheduler` |

- Target UI (`DesignSystem`, `Navigation`, `Feature*`, `EmbeddedShared`, `AppShell` + test của chúng) dùng `.defaultIsolation(MainActor.self)`. `Types`, `Storage`, `Networking`, `PokemonDomain`, `PokemonData`, `<X>Domain`, `<X>Data` **không** (model / repository chạy ở mọi luồng); store trong `<X>Domain` tự ghi `@MainActor`.
- **Chỉ `AppShell` và tầng `<X>Data` import `PokemonData`** (`<X>Data` chỉ khi đọc DTO Pokémon: Favourite, Quiz, Chatbot), chỉ `AppShell` import `<X>Data` và `Feature<X>`; chỉ `AppShell` và `TestSupport` import `ServerRules`; `Networking` chỉ dùng ở `PokemonData`, `<X>Data`, `AppShell`, nhóm `Embedded`.
- Tên target tránh trùng hệ thống: **không** đặt `Network` (trùng framework của Apple) hay `Data` (trùng `Foundation.Data`: không viết được `Data.TênKiểu`) — đã gặp khi chạy thử. Tên **thư mục** thì được: `Business/Pokemon/Data` chứa module `PokemonData`.
- Product của package: `AppShell`, `RewardsHost`, `CollectionHost` (I30) (từ I25; có 2 product nên scheme của package tên `PokePokeKit-Package`, Makefile dùng tên này). Debug tool **không** nằm trong package (debugtool.md §1).
- Mỗi target có thư mục `Sources/<Nhóm>/<Target>/` (`path:` trong `Package.swift`) với ít nhất 1 file, mỗi test target ít nhất 1 `@Test`.

### 4.1. Nhóm target và thư mục (I31a–I31i)

```
Sources/
  Core/          Types/ Storage/ Networking/        ← không biết gì về app này, chép sang app khác được
  DesignSystem/  Localization/  Navigation/         ← giao diện dùng chung, không có nhóm
  ServerRules/                                      ← quy ước của server mình (header, mã lỗi)
  Business/      Pokemon/{Domain,Data}/                   ← Pokémon (nhiều feature dùng)
  Features/      FeatureAuth, FeatureFavourite, FeatureCredit, FeaturePayment, FeatureQuiz, FeatureChatbot   {Domain,Data,Presentation}/
                 FeatureOnboarding                                                                    {Domain,Presentation}/
                 FeatureHome, FeatureDetails, FeatureExplore, FeatureMe                          {Presentation}/
                 FeatureAnalytics, FeatureFlag, FeatureAppUpdate, FeatureHeartbeat                    {Domain,Data}/, không màn
  Embedded/      Shared/ RewardsHost/ CollectionHost/  ← phần chung + mỗi trang đa nền tảng một target cầu nối
  AppShell/                                         ← dựng và ghép app (chỗ duy nhất thấy mọi target)
  TestSupport/                                      ← chỉ test target; Fakes/ (một fake một file), Helpers/
Tests/<cùng cây>                                    ← feature chia tầng: Tests/Features/Feature<X>/{Domain,Data,Presentation}/
```

Quy tắc chọn chỗ cho file mới: CLAUDE.md, "Cấu trúc thư mục". Phụ thuộc (mũi tên = "được import"):

```
AppShell ──▶ Feature<X> (màn) ──▶ DesignSystem / Localization / Navigation
               Feature<X> ──▶ <Y>Domain (của mọi feature), PokemonDomain ──▶ Core
               Navigation ──▶ AnalyticsDomain, FlagDomain
AppShell ──▶ <X>Data ──▶ <X>Domain, <Y>Domain, PokemonData ──▶ PokemonDomain, Core
AppShell ──▶ Embedded ──▶ Core
AppShell ──▶ ServerRules ──▶ Core
```

`<Y>Domain` không tạo vòng (SwiftPM chặn): `AuthDomain` → `FavouriteDomain` → `PokemonDomain`; `PaymentDomain` → `CreditDomain`.

Trong target:

```
Business/<X>/Domain/{Model,Repository}/
Business/<X>/Data/{Remote,Local,Repository}/
ServerRules/ (để phẳng)
Feature<X>/Domain/{Model,Repository,State}/          State/ = store dùng chung
Feature<X>/Data/{Remote,Local,Repository}/           Remote = DTO, body request · Local = @Model, @ModelActor, bản lưu · Repository = cài đặt
Feature<X>/Presentation/                             một màn: View, ViewModel, Previews + Components/ (view con)
FeatureChatbot/Presentation/Components/Bubbles/         mỗi loại thẻ trả lời của chatbot và mảnh của chúng
Feature<X>/Presentation/<Màn>/                       từ hai màn: <Màn>View, ViewModel + Components/; dùng chung ở Presentation/
AppShell/                     ← RootView.swift + Config/ Container/ CrossPlatform/ Lifecycle/ System/
  Container/                  ← AppContainer (+Live, +ViewModels), Repositories, HTTPClientHandlers, DeferredHandler
  CrossPlatform/              ← nối trang đa nền tảng với app: mỗi trang một file AppContainer+<Trang> (+Rewards; I30: +Collection)
  Lifecycle/                  ← AppLifecycle (khởi động, lên / xuống nền, heartbeat, ghi màn, quyền notification), LinkOpener (deeplink, notification, callback Google)
DesignSystem/                 ← Theme/ Icon/ Components/{State,Image,Pokemon,Layout}/ (component chỉ một feature dùng thì nằm trong feature đó)
Tests/AppShellTests/          ← Container/ CrossPlatform/ Lifecycle/ … như AppShell
Tests/Business/Pokemon/Data/  ← test của PokemonData (Fixtures/ ở trong)
App/DebugTool/                ← (App target) DebugTool.swift + Bug/ Menu/ Network/ Notification/ Storage/
```

- **Một file một kiểu chính**, file mang tên kiểu đó. Được đi kèm: kiểu nhỏ chỉ tồn tại như một phần của kiểu chính (`QuizOption` cạnh `Quiz`, `PaymentStatus` cạnh `Payment`, `private` helper), và protocol cùng cài đặt thật duy nhất bé của nó (`KeyValueStore` + `UserDefaultsStore`).
- Tính năng mới: `Features/Feature<X>/{Domain,Data,Presentation}` (chỉ tầng cần), thêm một mục vào `features` trong `Package.swift`.
- Hai file trong một target không được trùng tên (SwiftPM).
- Swift không chặn việc import một module chỉ phụ thuộc bắc cầu, nên `make lint` (`scripts/check-structure.sh`) là chốt duy nhất: không có thư mục lạ; `Business/<X>` chỉ có `Domain/`, `Data/`; `ServerRules` chỉ import `Networking` và chỉ `AppShell` / `TestSupport` import nó; `<X>Domain` thuần; `<X>Data` / màn không import `<Y>Data`; màn không import `Networking` / `PokemonData` / feature khác; nguồn của nhóm `Core` không có từ riêng của app (`v1/`, `X-App`, `pokepoke`, `feature_disabled`...); tầng model / dữ liệu đúng thư mục `<Loại>/`; `AppShell` chỉ có `RootView.swift` và các thư mục ở trên; ở tầng model / dữ liệu và `AppShell` không file nào khai báo hai kiểu trở lên ngoài danh sách được phép trong script.

## 5. Cấu hình môi trường

| Cấu hình (Debug / Release) | Bundle ID | Tên hiển thị | `ENV_NAME` | `BASE_URL` | `DEEPLINK_SCHEME` | Google Cloud project |
|---|---|---|---|---|---|---|
| `Dev Debug`, `Dev Release` | `com.khangtm.pokepoke.dev` | PokePoke Dev | `dev` | `https://dev.pokepoke-khang.duckdns.org/` | `pokepoke-dev` | `pokepoke2026` |
| `QA Debug`, `QA Release` | `com.khangtm.pokepoke.qa` | PokePoke QA | `qa` | `https://qa.pokepoke-khang.duckdns.org/` | `pokepoke-qa` | `pokepoke2026` |
| `Prod Debug`, `Prod Release` | `com.khangtm.pokepoke` | PokePoke | `prod` | `https://pokepoke-khang.duckdns.org/` | `pokepoke` | `pokepoke2026-prod` |

- Scheme Xcode: `PokePoke-Dev`, `PokePoke-QA`, `PokePoke-Prod` (run = `X Debug`). Ba app cài song song trên một simulator.
- Google: `GOOGLE_SERVER_CLIENT_ID` = **Web client ID** (cùng giá trị app Android, không bí mật): dev + qa `477109968891-l27b8p3qsflh5tjtehs2jpmvqashm6up.apps.googleusercontent.com`, prod `702504399810-migqersqv7ipiuv8hc9a6mhhp8ff9tkv.apps.googleusercontent.com`. `GOOGLE_IOS_CLIENT_ID` (iOS OAuth client, user tạo ở I10, 2026-12-16) và `GOOGLE_REVERSED_CLIENT_ID` (URL scheme callback = client ID đảo ngược) — điền vào xcconfig ở **I11** (trước đó để trống; nút đăng nhập báo lỗi `auth_google_failed`). Không phải bí mật:

  | Cấu hình | `GOOGLE_IOS_CLIENT_ID` | `GOOGLE_REVERSED_CLIENT_ID` |
  |---|---|---|
  | Dev | `477109968891-ocoiocckhcmdia4urljekkgphe2r4urg.apps.googleusercontent.com` | `com.googleusercontent.apps.477109968891-ocoiocckhcmdia4urljekkgphe2r4urg` |
  | QA | `477109968891-4ueg27c2ft9t1gmrurn7tudiq3b1ultb.apps.googleusercontent.com` | `com.googleusercontent.apps.477109968891-4ueg27c2ft9t1gmrurn7tudiq3b1ultb` |
  | Prod | `702504399810-vq090l2k1v9d0ja6a4hj2aduccirbda8.apps.googleusercontent.com` | `com.googleusercontent.apps.702504399810-vq090l2k1v9d0ja6a4hj2aduccirbda8` |
- Ký: chỉ simulator, `CODE_SIGN_IDENTITY = "-"`, không team. **Đã thử: Keychain chạy được trên simulator với cấu hình này** (không cần entitlement).
- Version: `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` trong `project.yml` (bắt đầu `0.1.0` / `1`). Không phát hành nên không có quy trình bump.

## 6. Mạng

- Mọi request đi qua `HTTPClient` với header sau (api.md đầu file; `Accept` / `Authorization` / `Content-Type` do client đặt, còn lại do `ClientHeaders` của `ServerRules`; định dạng lỗi và `426` / `403` / `token_expired` do `HTTPErrorRules.server`):
  - `Accept: application/json`; `Accept-Language`: ngôn ngữ app đang hiển thị (`en` / `vi`, đọc mỗi request).
  - `X-Device-Name`: simulator → `"<SIMULATOR_DEVICE_NAME> (Simulator)"` (biến môi trường có sẵn trong simulator, vd. `iPhone 17 (Simulator)`); máy thật → `UIDevice.current.model`. Chỉ ký tự ASCII in được, tối đa 64 ký tự, rỗng → `"iPhone"`.
  - `Authorization: Bearer <token>` khi có session.
  - Body JSON: `Content-Type: application/json`.
- Lỗi: `HTTPClient.send` là `async throws(AppError)` và tự dịch (bảng dưới). `401` của request **có** token (trừ request `reportsUnauthorized: false`, vd. heartbeat) → gọi `onUnauthorized(token)` trước khi throw → `SessionStore.handleUnauthorized` xóa session cục bộ (không gọi API logout).
- Ngày giờ: ISO-8601, có hoặc không có phần thập phân giây (`JSONCoding.decoder`, contracts.md §4).
- Ảnh: `URLCache.shared = URLCache(memoryCapacity: 50 MB, diskCapacity: 200 MB)` đặt một lần lúc khởi động (`AppContainer.live`), `AsyncImage` dùng cache này.
- Bảng dịch lỗi (`AppError(_:)` ở `Types` + `HTTPClient`):

| Tình huống | `AppError` |
|---|---|
| `URLError` (mất mạng, timeout, không tìm thấy host...) trừ `.cancelled` | `.noConnection` |
| `URLError.cancelled`, `CancellationError` | `.cancelled` (UI bỏ qua) |
| HTTP 404 | `.notFound` |
| HTTP không 2xx khác | `.server(status:code:)` — `code` = `error.code` của body (`nil` nếu không đọc được) |
| `DecodingError`, dữ liệu sai (vd. `status` lạ khi đăng nhập) | `.invalidData` |
| SwiftData / Keychain lỗi | `.storage` |
| Còn lại | `.unknown` |

Kết quả nghiệp vụ dùng giá trị, không dùng lỗi, khi có nhánh riêng trên UI: `SearchOutcome.notFound`. Token Google bị từ chối = `.server(401, "invalid_google_token")`, text riêng qua `error.message`.

## 7. Lưu trữ

| Dữ liệu | Nơi | Khóa / file | Xóa khi |
|---|---|---|---|
| Session (cặp token, hạn, user) | Keychain (`KeychainStore(service: "<bundleId>.auth")`) | `access_token`, `access_token_expires_at`, `refresh_token`, `refresh_token_expires_at`, `user_id`, `email`, `display_name`, `logged_in_at` (từ I17; trước đó `token`, `expires_at`) | logout, 401, **lần chạy đầu sau khi cài** (Keychain còn sau khi gỡ app — xem dưới) |
| Onboarding xong | UserDefaults | `onboarding.completed` = `"true"` | — |
| Đã hỏi quyền notification | UserDefaults | `notification.permission_asked` = `"true"` | — |
| Heartbeat | UserDefaults | `heartbeat.installation_id`, `heartbeat.last_sent_at` (epoch giây), `heartbeat.last_sent_signature` | gỡ app (UserDefaults mất theo app → id mới, đúng api.md §11.1) |
| Đánh dấu đã cài | UserDefaults | `app.installed` | — |
| Cache Pokémon | SwiftData (`Application Support/pokemon.store`), bảng `CachedPokemon`, `CacheValue` | summary, vị trí trong list, detail (JSON), tổng số | schema đổi (tự xóa tạo lại) |
| Cache favourite | SwiftData, bảng `CachedFavourite` | danh sách favourite | logout, 401 |
| Công tắc chia sẻ dữ liệu sử dụng | UserDefaults | `analytics.sharing_disabled` | — |
| Hàng chờ sự kiện (tối đa 500) | SwiftData, bảng `CachedEvent` | api.md §15 | gửi xong, tắt công tắc, cờ `event_tracking` tắt |
| Debug tool | UserDefaults | `debugtool.bug_side`, `debugtool.bug_fraction` | — |

- **Keychain sống qua gỡ / cài lại app** (khác Android). `AppContainer.live` khi khởi động: nếu UserDefaults chưa có `app.installed` → xóa toàn bộ Keychain service auth, rồi ghi `app.installed = "true"`.
- Mọi khóa UserDefaults có tiền tố như trên, ghi chuỗi (`KeyValueStore` chỉ có API chuỗi, contracts.md §1). `onboarding.completed` / `notification.permission_asked` đọc ghi qua `AppSettings`.
- `-uitest-reset`: xóa UserDefaults của app (→ lần chạy coi như mới cài → xóa Keychain) và dùng SwiftData **trong bộ nhớ** cho lần chạy đó.

## 8. Đa ngôn ngữ

- Một file `Packages/PokePokeKit/Sources/Localization/Resources/Localizable.xcstrings` (en + vi). Bản đầy đủ **có sẵn** ở [`docs/resources/Localizable.xcstrings`](resources/Localizable.xcstrings) (sinh từ strings của app Android bằng `docs/resources/android-strings-to-xcstrings.py`, thêm vài key riêng iOS). I02 chỉ việc copy. Key mới: thêm vào file trong package (cả `en` và `vi`, `"extractionState": "manual"`), tiền tố theo màn (`home_`, `details_`, `favourite_`, `me_`, `auth_`, `onboarding_`, `ui_`, `designsystem_`, `error_`).
- Định dạng: `%1$@` (chuỗi), `%1$ld` (số nguyên, truyền `Int`), `%1$.1f` (số thực, truyền `Double`).
- **Ngôn ngữ = ngôn ngữ app đang chạy** do iOS chọn: theo danh sách ngôn ngữ của máy, hoặc người dùng chọn riêng cho app ở Settings → PokePoke → Language (iOS tự khởi động lại app sau khi đổi). Không có bộ đổi ngôn ngữ trong app, không cần cập nhật trực tiếp.
- `Info.plist` có `CFBundleLocalizations = [en, vi]` để Settings hiện lựa chọn. **Lưu ý khi thử**: Settings chỉ hiện mục Language của app khi máy có **từ 2 ngôn ngữ trở lên** trong Settings → General → Language & Region.
- Tra chuỗi: `L10n.string("home_tab")`, `L10n.string("home_search_not_found", query)` (đọc `Bundle.module` của target Localization theo `L10n.language`). Test / preview cố định ngôn ngữ: `L10n.string(key, language: "vi")`. Thử nhanh tiếng Việt: chạy app với launch argument `-AppleLanguages (vi)` (cùng cơ chế với chọn ngôn ngữ trong Settings) — **đã chạy thử**.
- `Accept-Language` = `L10n.language`; ngày giờ hiển thị bằng `Date.FormatStyle` với `Locale(identifier: L10n.language)`.
- Tên hiển thị app (`CFBundleDisplayName`) không dịch.

## 9. Test

- Mỗi target có test target (bảng §4). Swift Testing: `@Test("mô tả hành vi bằng tiếng Anh")`, `#expect`, `#require`, `await #expect(throws: AppError.notFound) { try await ... }`. Test của ViewModel / store đánh dấu `@MainActor` (struct test `@MainActor struct XxxTests`).
- **Fake, không mock framework**: `TestSupport/Fakes/` (một fake một file) có `FakePokemonRepository`, `FakeFavouritesRepository`, `FakeAuthRepository` (class `@MainActor`, test gán kết quả rồi gọi), `Fixtures` (ở `TestSupport/Helpers/`). `FakeTransport` trả response định sẵn theo "METHOD path", ghi lại request.
- PokemonData test: `HTTPClient` thật + `FakeTransport` + JSON **thật** của backend dev (`Tests/Business/Pokemon/Data/Fixtures/*.json`, tải bằng `curl`, đọc bằng `Bundle.module.url(forResource:withExtension:subdirectory: "Fixtures")`; thư mục **không** được tên `Resources` — codesign bundle test lỗi) + `PokemonDatabase.makeContainer(inMemory: true)` mới cho mỗi test.
- Không unit test `KeychainStore` (Keychain trong test của package không có app host); dùng `InMemorySecureStore`.
- Test chuỗi bất đồng bộ có thứ tự (vd. "clear trong lúc sync"): khởi chạy bằng `Task { }`, đợi trạng thái trung gian bằng `while x != y { await Task.yield() }`, không dùng `sleep`.
- UI test (XCUITest, `UITests/`): **không gọi mạng thật**. Luồng không cần dữ liệu: onboarding lần đầu / lần sau, đổi tab, tab Me / Favourite chưa đăng nhập, deeplink cần đăng nhập → sheet Login, debug tool. Luồng Home (lưới, cuộn tải thêm, tìm kiếm, bấm card → Login, tiếng Việt) dùng **backend giả** trong app: launch argument `-uitest-stub-network` (contracts.md §10.3, chỉ bản Debug). Launch argument `-uitest-reset` + `-AppleLanguages (en)`. Phần tử cần tìm có `accessibilityIdentifier` (screens.md). Kiểm tiêu đề tab bằng `app.navigationBars["Home"]`.
- `#Preview` cho view con stateless (dữ liệu dựng tại chỗ, vì target thường không phụ thuộc `TestSupport`).

## 10. Checklist trước mỗi commit

1. `make check-fast` xanh, hoặc `make check` khi `CLAUDE.md` ("Kiểm ở máy") yêu cầu. Các dòng `error: the following command failed with exit code 0 but produced no further output` là nhiễu của `xcodebuild -quiet`, bỏ qua nếu lệnh kết thúc OK. Cảnh báo `ld: warning: ... AppCheckCore.o` của GoogleSignIn cũng bỏ qua.
2. `grep -rn 'Text("' Packages/PokePokeKit/Sources` không ra chuỗi hiển thị cố định.
3. `grep -rnE 'try!|as!|print\(|DispatchQueue|@unchecked' Packages/PokePokeKit/Sources App` rỗng.
4. `make lint` sạch: luật import giữa các nhóm và trong feature (§4.1).
5. Model không thêm `Codable` mới ở `PokemonDomain` / `<X>Domain` (`PendingPayment` là bản lưu có sẵn); `grep -rn '@Model' Packages/PokePokeKit/Sources | grep -v -e Business/Pokemon/Data -e '/Data/'` rỗng; độ thuần của `PokemonDomain` / `<X>Domain` do `make lint` kiểm.
6. ViewModel / store có `catch .cancelled` trước `catch` chung ở mọi chỗ gán lỗi lên UI.
7. Key mới có cả `en` và `vi`.
8. Từ I15: không file nào ngoài `App/DebugTool/`, `AppTests/`, `UITests/` nhắc tới `DebugTool` trừ 2 chỗ `#if DEBUGTOOL` trong `App/PokePokeApp.swift`; `make check` in `Prod Debug=0, Prod Release=0`.
9. Tick task trong `docs/tasks.md`, ghi quyết định mới vào `docs/decisions.md`.
