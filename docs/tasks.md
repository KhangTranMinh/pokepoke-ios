# Poke Poke iOS — Danh sách task

> Làm **tuần tự**, mỗi lần **một** task, theo quy trình trong `CLAUDE.md` (branch, đúng 1 commit, PR, user merge). Task gắn **(user)** do user làm; agent chỉ kiểm tra rồi dừng nếu thiếu.
>
> Trước khi làm một task, đọc: phần "Đọc" của task đó + [plan.md](plan.md) §3 (luật tầng) + §10 (checklist). Không đoán API: tài liệu ở đây là nguồn chuẩn; với API backend đọc `../pokepoke-backend/docs/api.md`.
>
> **Code "(đã chạy thử)" trong docs: copy nguyên văn**, kể cả test. I01–I06 gần như chỉ là chép code mẫu theo đúng đường dẫn; từ I07 viết code mới theo cùng mẫu.
>
> **DoD chung (mọi task từ I01):** kiểm ở máy xanh: `make check-fast`, hoặc `make check` đầy đủ khi `CLAUDE.md` ("Kiểm ở máy") yêu cầu; checklist plan.md §10 sạch; code mới có test (Swift Testing) theo mục "Test"; không chuỗi hiển thị hardcode; task được tick `[x]`; quyết định mới ghi `decisions.md`; check CI `build` xanh; đang `CI_SKIP` (scaffold.md §7) nên body PR phải có output lệnh kiểm ở máy.
>
> Bị kẹt > 3 lần sửa cùng một lỗi compile / test: xem bảng lỗi scaffold.md §9, "Bẫy Swift 6" trong `CLAUDE.md`, navigation.md §6; vẫn kẹt thì ghi lỗi và cách đã thử vào body PR, chọn phương án đơn giản hơn nhất quán với docs, ghi `decisions.md`. Không tắt test, không xóa luật để cho xanh.

## Giai đoạn 0 — Chuẩn bị

- [x] **I00 (user): Công cụ.** Xcode 27.3 + iOS 27.3 simulator runtime, `xcodegen` 2.49.1, `configs/credentials/.env` có `GITHUB_TOKEN`. Đã kiểm 2026-12-15.

## Giai đoạn 1 — Nền (chép code mẫu)

- [x] **I01: Khung project.**
  - Đọc: [scaffold.md](scaffold.md) (toàn bộ), plan.md §2, §4, §5.
  - Làm: tạo đúng các file ở scaffold.md §1–§8 (copy nguyên văn): `project.yml`, `Makefile`, `scripts/simulator.sh` (`chmod +x`), 3 xcconfig, `App/Info.plist`, `App/PokePokeApp.swift` (bản I01), `Packages/PokePokeKit/Package.swift`, file giữ chỗ cho 15 target + 1 test cho 14 test target, `Core/AppConfig.swift`, `AppShell/RootView.swift` (màn tạm), `Localization/Resources/Localizable.xcstrings` (copy `docs/resources/Localizable.xcstrings`), `AppDataTests/Fixtures/placeholder.json`, `UITests/LaunchTests.swift`, `.github/workflows/ci.yml`, thêm `build/` vào `.gitignore`.
  - Kiểm tay: `make check`; lệnh `plutil` ở scaffold.md §4; cài cả 3 app thấy 3 icon "PokePoke Dev", "PokePoke QA", "PokePoke".
  - Không commit `PokePoke.xcodeproj` và `build/`.

- [x] **I02: Core + Localization.**
  - Đọc: contracts.md §0, §1, §2; plan.md §6 (bảng lỗi), §7, §8.
  - Làm: `Core/AppError.swift`, `Core/AppSettings.swift`, `Core/Stores.swift`, `Localization/L10n.swift` (copy contracts.md). Xóa file giữ chỗ của hai target.
  - Test: copy `CoreTests/AppErrorTests.swift`, `LocalizationTests/L10nTests.swift` (Phụ lục A); thêm: `InMemorySecureStore` nhánh `fail`; `AppError.message` cho `.storage`, `.invalidData`, `.server(500, nil)`.

- [x] **I03: DesignSystem.**
  - Đọc: contracts.md §3.
  - Làm: 4 file đã chạy thử (§3.1); `PokeColor` + helper hex + `prefersWhiteText` (§3.2); `TypeChip`, `PokeballIcon`, `RemoteImage` (§3.3), rồi đổi `PokemonCard` dùng `RemoteImage`. Mỗi view một `#Preview` (thêm bản `.preferredColorScheme(.dark)`).
  - Test: copy `DesignSystemTests/DesignSystemTests.swift` (Phụ lục A); thêm hex → thành phần màu, `prefersWhiteText` (≥ 4 màu type).

- [x] **I04: Networking.**
  - Đọc: contracts.md §4, §8.1, §8.3; plan.md §6; api.md đầu file + §7.
  - Làm: `Networking/HTTPClient.swift`, `TestSupport/FakeTransport.swift`, `TestSupport/Recorders.swift` (copy).
  - Test: copy `NetworkingTests/HTTPClientTests.swift` (Phụ lục A); thêm: header `Accept`, `Content-Type` khi có body, query; không token → không `Authorization`; 401 không token / path `v1/heartbeat` → không gọi `onUnauthorized`; 429 có body → `.server(429, "rate_limited")`; body lỗi không phải JSON → `code nil`; ngày ISO có / không phần thập phân; `deviceName` cắt 64 ký tự.

- [x] **I05: Domain + AppData (SwiftData).**
  - Đọc: contracts.md §0, §5, §6, §8.2; plan.md §3 (luật 1, 6, 9), §7; api.md §2–§6.
  - Làm: Domain — `PokemonModels.swift`, `AccountModels.swift`, `Repositories.swift`. AppState (target mới, `Package.swift` theo scaffold.md §3) — `FavouritesStore.swift`, `SessionStore.swift`. AppData — `DTO.swift`, `CacheModels.swift`, `CacheRecords.swift`, `PokemonCache.swift`, `PokemonRepositoryImpl.swift`, `FavouritesRepositoryImpl.swift`, `AuthRepositoryImpl.swift`. TestSupport — `Fakes.swift`. Fixture JSON (lệnh `curl` ở contracts.md §6.9); xóa `placeholder.json` và test đọc nó.
  - Test: copy `AppDataTests/PokemonRepositoryTests.swift`, `AccountRepositoryTests.swift` (contracts.md §6.9), `CacheRecordsTests.swift`, `AppStateTests/FavouritesStoreTests.swift`, `SessionStoreTests.swift` (Phụ lục A). Thêm: page offset 20 lưu đúng vị trí; detail 404 → `.notFound`; favourites `add` / `remove` cập nhật cache; `refreshAccount` khác `user_id` → `.notFound`; `SessionStore.start()` khi chưa đăng nhập không gọi repository.
  - Bẫy: luôn `do throws(AppError)` (contracts.md §0); `#Predicate` với `Optional` khó dùng → `position` là `Int`, `-1` = chưa biết (đã làm sẵn).

- [x] **I06: App chạy được — điều hướng, Onboarding, Login, Home.**
  - Đọc: navigation.md (toàn bộ); screens.md §0–§4; contracts.md §7, §9, §10.
  - Làm (copy): `Navigation/Router.swift`, `Navigation/DeepLink.swift`; `FeatureOnboarding/*`, `FeatureAuth/*`, `FeatureHome/*` (screens.md §2–§4); `AppShell/AppContainer.swift` (contracts.md §9), `AppShell/RootView.swift` (navigation.md §5); `App/PokePokeApp.swift`, `App/GoogleSignInTokenSource.swift` (contracts.md §10); `UITests/LaunchTests.swift` bản Onboarding (screens.md §2). Thêm: trong `AppContainer.live` đặt `URLCache.shared = URLCache(memoryCapacity: 50_000_000, diskCapacity: 200_000_000)` (plan.md §6); `.tint(PokeColor.primary)` trên `TabView`; Onboarding / Login dùng `PokeballIcon`. Xóa file giữ chỗ còn lại của các target này.
  - Test: copy `NavigationTests/RouterTests.swift` (Phụ lục A), `FeatureOnboardingTests`, `FeatureAuthTests`, `FeatureHomeTests` (screens.md), `AppShellTests/AppContainerTests.swift` (contracts.md §9). Thêm: `Router.push` route cần đăng nhập khi chưa đăng nhập → sheet; `AppContainer.open` với URL mà fake Google `handle` trả true → không điều hướng.
  - Kiểm tay (bản Dev, simulator có mạng): lần đầu thấy Onboarding → Skip → lưới Pokémon; cuộn tải thêm; kéo làm mới; tìm "pikahcu" ra Pikachu, xóa chữ quay lại list; bấm một Pokémon → sheet Login (chưa có client ID → bấm Google báo `auth_google_failed`); iPad `iPad Pro 11-inch (M5)`: split view + placeholder; chạy với `-AppleLanguages (vi)` thấy tiếng Việt.

- [x] **I06a: UI test luồng chính (backend giả).** Thay phần "Kiểm tay" của I06 bằng UI test tự động; không gọi mạng thật.
  - Đọc: plan.md §9 (UI test); contracts.md §10.1, §10.3, §10.4; navigation.md §7.
  - Làm (copy): `App/UITestNetworkStub.swift` (contracts.md §10.3); trong `App/PokePokeApp.swift` thay khối tạo `container` bằng bản ở §10.1 (`wrapTransport` có `UITestNetworkStub.wrap`); `UITests/HomeFlowUITests.swift` (§10.4). Không sửa package.
  - Test: `make check` chạy cả `HomeFlowUITests` (UI test: 6 mới + 1 của `LaunchTests` = 7, ghi số đếm vào body PR). Chạy `make test-ui` 2 lần liền đều xanh (UI test không được chập chờn).
  - Bẫy: sau khi bấm Search, nút "Cancel" của `.searchable` biến mất → xóa chữ bằng `XCUIKeyboardKey.delete` (đã làm sẵn trong §10.4). Simulator báo "Busy" → `xcrun simctl shutdown all` rồi chạy lại.

## Giai đoạn 2 — Tính năng (viết theo mẫu Home)

- [x] **I07: Details.** Đọc: screens.md §5; contracts.md §3.2 (màu type). Làm: `FeatureDetails` (`DetailsViewModel`, `DetailsView`, `TypeColors.swift`, `evolutionText`), `AppContainer.makeDetailsViewModel(pokemonId:)` truyền `favourites: nil`, thay `destination(.details)` trong `RootView`. Details cần đăng nhập nên chỉ xem thật được sau I11 — trước đó kiểm bằng test + `#Preview` với `PokemonDetail` dựng tại chỗ. Test: screens.md §5.

- [x] **I08: Favourite.** Đọc: screens.md §5 (nút tim), §6. Làm: `FeatureFavourite` (`FavouriteViewModel`, `FavouriteView`), `AppContainer.favourite` (lazy), thay tab Favourite trong `RootView`; `makeDetailsViewModel` truyền `favourites: favourites` (hiện nút tim). Test: screens.md §6 + toggle ở Details. UI test: tab Favourite chưa đăng nhập thấy `favourite_login`.

- ~~I09~~ **Bỏ qua** — tab Me + Sessions chuyển thành **I11a** (làm sau I11 để có đăng nhập Google thật trước). Không làm gì ở đây, sang task kế tiếp.

- [x] **I10 (user): iOS OAuth client.** Xong 2026-12-16 — giá trị ở plan.md §5 (client `stg` user tạo thêm không dùng: iOS không có cấu hình stg).
  - Google Cloud Console → APIs & Services → Credentials → Create credentials → OAuth client ID → **iOS**: project `pokepoke2026` cho bundle ID `com.khangtm.pokepoke.dev` và `com.khangtm.pokepoke.qa` (2 client); project `pokepoke2026-prod` cho `com.khangtm.pokepoke`. Không cần App Store ID / Team ID.
  - Gửi agent 3 cặp (client ID, iOS URL scheme = reversed client ID dạng `com.googleusercontent.apps.<số>-<chuỗi>`). Không phải bí mật.

- [x] **I11: Đăng nhập Google thật.**
  - Làm: điền `GOOGLE_IOS_CLIENT_ID` + `GOOGLE_REVERSED_CLIENT_ID` vào 3 xcconfig theo bảng plan.md §5 (Info.plist đã có `CFBundleURLTypes` dùng `$(GOOGLE_REVERSED_CLIENT_ID)`, scaffold.md §4). Không đổi code trừ khi kiểm tay lỗi.
  - Backend không cần đổi: ID token có `aud` = Web client ID vì GoogleSignIn gửi `serverClientID` làm `audience`. Nếu thực tế bị `invalid_google_token`: user thêm iOS client ID vào `GOOGLE_CLIENT_IDS` của env backend (ngăn cách bằng dấu phẩy, restart service).
  - DoD (user kiểm tay bản Dev): bấm một Pokémon → sheet Login → đăng nhập Google → Details mở (xem đủ header / stats / tiến hóa); bấm tim → toast, tab Favourite có Pokémon đó; vuốt xóa ở Favourite → mất, Details hết tim; tắt mở lại app vẫn đăng nhập. (Tab Me / Sessions / đăng xuất kiểm ở I11a.)
  - Đổi thứ tự 2026-12-18: I11 làm trước tab Me (I11a) để có đăng nhập thật sớm, kiểm tay Details / Favourite; tab Me vẫn là placeholder.

- [x] **I11a: Tab Me + Sessions** (trước đây là I09). Đọc: screens.md §7, §7a. Làm: `FeatureMe` (`MeViewModel`, `MeView`, `SessionsViewModel`, `SessionsView`); `AppContainer.me` (lazy; `openSettings` mở `UIApplication.openSettingsURLString` bằng `UIApplication.shared.open`), `makeSessionsViewModel()`; thay tab Me + `destination(.sessions)`; `RootView` `.onChange(of: container.session.isLoggedIn)` → false thì `router.open(.init(tab: router.selectedTab))`. Test: screens.md §7, §7a. UI test: tab Me chưa đăng nhập thấy `me_login`, hàng `me_language` hiện "English". Kiểm tay (bản Dev, đăng nhập Google thật từ I11): tab Me hiện tên / email; Me → Sessions thấy "iPhone 18 Pro (Simulator)"; đăng xuất → Favourite về nút đăng nhập.

## Giai đoạn 3 — Ngoài app + giám sát

- [x] **I12: Deeplink + UI test điều hướng.** Đọc: navigation.md §2, §7. Làm: mục "Thử deeplink" trong `README.md`. Test: `AppShellTests` — `AppContainer.open(url)` cho mọi dòng bảng navigation.md §2 (đã / chưa đăng nhập, chưa onboarding). UI test: dòng I12 của navigation.md §7.

- [x] **I13: Notification giả lập.** Đọc: navigation.md §3. Làm: protocol `NotificationPermission` trong AppShell (`func request() async`, `func isAuthorized() async -> Bool`; bản thật bọc `UNUserNotificationCenter`), xin quyền một lần theo navigation.md §3; `Tools/push/random-pokemon-{dev,qa,prod}.apns`; README mục "Thử notification". Test: chỉ hỏi một lần; không hỏi khi chưa xong onboarding; `openNotification` payload đúng / `type` lạ / id sai. Kiểm tay: cấp quyền → `simctl push` → bấm banner → Details (chưa đăng nhập → Login trước).

- [x] **I14: Heartbeat.** Đọc: contracts.md §5.6, §6.8; api.md §11. Làm: `HeartbeatScheduler` (AppState), `HeartbeatRepositoryImpl` (AppData), `FakeHeartbeatRepository` (TestSupport), `AppContainer.heartbeat`. `RootView`: `.onChange(of: scenePhase)` → `.active` gọi trigger; `.onChange(of: container.session.session?.userId)` gọi trigger. `HeartbeatDeviceInfo`: `flavor = config.envName`, `appVersion`, `buildNumber`, `osVersion = UIDevice.current.systemVersion`, `deviceModel = ClientHeaders.deviceName(model: UIDevice.current.model)`, `locale = L10n.language`, `pushEnabled = await NotificationPermission.isAuthorized()`. (Đổi ngôn ngữ ở Settings → iOS khởi động lại app → `.active` gửi.) Test: contracts.md §5.6; repository (body đúng field, `platform = "ios"`, installation id ổn định, lastSent lưu / đọc). DoD thêm (user): mở app Dev → thấy thiết bị iOS ở `https://dev.pokepoke-khang.duckdns.org/admin/devices`.

- [x] **I15: Debug tool (con bọ).**
  - Đọc: [debugtool.md](debugtool.md) (toàn bộ).
  - Làm: đúng debugtool.md §1–§5: `scripts/check-prod-clean.sh` + Makefile; 3 xcconfig; `project.yml` (cờ, target `PokePokeTests`, scheme Dev); `App/PokePokeApp.swift` 2 chỗ `#if DEBUGTOOL` (`AppContainer.live` đã có `wrapTransport`); 8 file `App/DebugTool/`; `AppTests/DebugToolTests.swift`; `UITests/DebugToolUITests.swift`.
  - DoD thêm: `make check` in `debugtool symbols: ... Prod Debug=0, Prod Release=0`; kiểm tay debugtool.md §6.

- [x] **I16: Rà soát cuối.** Checklist plan.md §10 trên toàn repo; đối chiếu từng màn với screens.md (light / dark, en / vi, iPhone + iPad, Dynamic Type `AX5` không vỡ bố cục, VoiceOver đọc được nút chỉ có icon); cập nhật `README.md` (build / chạy / test, 3 cấu hình, thử deeplink, notification, đổi ngôn ngữ ở Settings); ghi các lệch còn lại vào `decisions.md`. Không thêm tính năng.

## Giai đoạn sau: access token JWT + refresh token (backend Phase 1e)

> Backend (Dev / QA / Prod) đã chuyển sang Phase 1e: `POST v1/auth/google` trả `session` dạng mới (`accessToken` / `refreshToken`), không còn `token` / `expiresAt`. Bản iOS hiện tại **không đăng nhập được** với backend mới. Android đã làm (T30). Không cần tương thích dữ liệu của bản app cũ (Keychain cũ coi như chưa đăng nhập).

- [x] **I17: Access token JWT + refresh token (tự refresh khi hết hạn).**
  - Đọc: contracts.md §11 (đặc tả của task này, toàn bộ), §4.1, §5.5, §6.7, §9; plan.md §7; `../pokepoke-backend/docs/api.md` §2 (model `Session`), §4.6, §4.9, §4.10, §5 / §7 (`401 unauthorized` vs `401 token_expired`), §8; debugtool.md §4 (`NetworkLog.swift`).
  - Làm: đúng contracts.md §11 — `Networking` (`TokenRefreshResult`, `HTTPClient` thêm `refresh`, gửi lại request một lần); `AppData` (`SessionTokensDTO`, `TokenStore` giữ cặp token, `AuthRepositoryImpl` lưu 4 khóa token mới, `refreshTokens(expired:)` single-flight, logout gửi `refreshToken`); `AppShell` (`TokenRefreshRelay`, nối vào `AppContainer.live`); debug tool che `accessToken` / `refreshToken` / `idToken` trong body; cập nhật plan.md §7 (khóa Keychain).
  - Test: contracts.md §11.6 (HTTPClient, AuthRepositoryImpl, debug tool).
  - DoD thêm (user, bản Dev): đăng nhập Google được; mở con bọ → Network log thấy `POST /v1/auth/google` 200, body token bị che; chờ access token hết hạn (> 15 phút, để app ở nền rồi mở lại) → bấm tim một Pokémon → Network log thấy `401 token_expired` → `POST /v1/auth/refresh` 200 → request gửi lại 200, vẫn đăng nhập; tab Me → Sessions vẫn thấy thiết bị này; Đăng xuất → Network log thấy `POST /v1/auth/logout` 204 (body có `refreshToken` bị che), và trên máy Android / trang admin phiên iOS biến mất.

## Giai đoạn sau: dọn cấu trúc theo best practice iOS

> Không đổi hành vi. **Ngoại lệ quy tắc "1 task = 1 commit"** (user yêu cầu): I18 là **một PR nhiều commit**, mỗi commit một mục dưới đây (dòng đầu `I18.<số>: <tóm tắt>`), commit docs đầu tiên `Docs: thêm I18`. Mỗi commit tự build được; `make check` xanh ở commit cuối.

- [x] **I18: Dọn cấu trúc file + asset + privacy manifest + swift-format.**
  - Đọc: plan.md §2 (module), §3 (luật tầng), §7, §10; scaffold.md (`project.yml`); contracts.md §1.3, §4.1, §6.1, §9, §11; debugtool.md §1.
  - **I18.1 Asset catalog.** `App/Assets.xcassets`: `AccentColor` (= `PokeColor.primary`: light `#BE1E37`, dark `#FF8A80`) và 3 app icon `AppIcon-Dev`, `AppIcon-QA`, `AppIcon` (Prod) — 1024×1024 single-size, không alpha. Hình: Pokéball phẳng trên nền `primary`; Dev / QA có dải chéo góc dưới ghi `DEV` / `QA` để phân biệt khi cài cùng lúc. Sinh PNG bằng script Swift (CoreGraphics + ImageIO, không thư viện ngoài) `scripts/make-icons.swift`, commit cả script và PNG. Mỗi xcconfig đặt `ASSETCATALOG_COMPILER_APPICON_NAME`; `project.yml` thêm `App/Assets.xcassets` vào sources của target `PokePoke`. Kiểm: simulator hiện đúng icon từng bản; banner notification có icon.
  - **I18.2 Privacy manifest.** `App/PrivacyInfo.xcprivacy`: `NSPrivacyTracking = false`, không tracking domain; `NSPrivacyCollectedDataTypes`: email + user ID (liên kết với user, mục đích App Functionality, không tracking); `NSPrivacyAccessedAPITypes`: `NSPrivacyAccessedAPICategoryUserDefaults` lý do `CA92.1`. Rà code xem còn API "required reason" nào khác (file timestamp, system boot time, disk space…: debug tool `StorageInspector` đọc ngày sửa file → `NSPrivacyAccessedAPICategoryFileTimestamp` lý do `C617.1` nếu có). Thêm vào resources của target `PokePoke`. `plutil -lint` sạch.
  - **I18.3 Tách file nhiều kiểu** (mỗi file một kiểu chính; extension / kiểu private nhỏ đi kèm được giữ):
    - `Networking/HTTPClient.swift` → `HTTPTransport.swift` (`HTTPTransport`, `URLSessionTransport`), `HTTPRequest.swift` (`HTTPMethod`, `HTTPRequest`), `TokenRefreshResult.swift`, `HTTPClient.swift`, `JSONCoding.swift`, `ClientHeaders.swift`.
    - `AppShell/AppContainer.swift` → `AppContainer.swift` (class + init + factory), `AppContainer+Live.swift` (`static func live`), `Relays.swift` (`UnauthorizedRelay`, `TokenRefreshRelay`), `DeviceEnvironment.swift`.
    - `AppData/DTO.swift` → `PokemonDTO.swift`, `FavouriteDTO.swift`, `AuthDTO.swift` (user, session tokens, login / refresh / logout body, device session).
    - `FeatureDetails/DetailsView.swift` → `DetailsView.swift` (màn + `DetailsContent`) và `Sections/` (`DetailsHeader.swift`, `AboutSection.swift`, `AbilitiesSection.swift`, `StatsSection.swift`, `EvolutionSection.swift` gồm `EvolutionNode`, `SectionTitle.swift`).
    - `Core/Stores.swift` → `KeyValueStore.swift` (`KeyValueStore`, `UserDefaultsStore`), `SecureStore.swift` (`SecureStore`, `KeychainError`, `KeychainStore`), `AppClock.swift`.
  - **I18.4 Code giả ra khỏi code thật.** `InMemoryKeyValueStore`, `InMemorySecureStore` chuyển từ `Core` sang `TestSupport`. `NoHeartbeatRepository`, `NoNotificationPermission`: bỏ làm giá trị mặc định trong `AppContainer.init` (test truyền fake rõ ràng: thêm `FakeNotificationPermission` vào TestSupport nếu chưa có, dùng `FakeHeartbeatRepository`); bản no-op cho `-uitest-reset` vẫn cần ở app thật → giữ, đổi tên `UITestNotificationPermission` và đặt cạnh chỗ xử lý `-uitest-reset` (`AppContainer+Live.swift`). `NoHeartbeatRepository` xoá nếu không còn nơi dùng. Cập nhật mọi test / preview bị ảnh hưởng. Preview cần store giả → dùng bản nhỏ `private` trong file preview hoặc `PreviewSupport` trong DesignSystem, không import TestSupport vào code thật.
  - **I18.5 Lặt vặt.** `#Preview` cho `LoginView` (light + dark, trạng thái đang đăng nhập). Gộp `Tools/push/*.apns` → `scripts/push/` (sửa README, navigation.md §3, debugtool.md nếu nhắc đường dẫn).
  - **I18.6 swift-format.** `.swift-format` ở gốc repo: `lineLength: 140`, `indentation: 4 spaces`, giữ các rule mặc định trừ rule gây sửa hàng loạt không đáng (ghi rõ rule tắt + lý do vào decisions.md). `make format` (`xcrun swift-format format -i -r --parallel App AppTests UITests Packages scripts`) và `make lint` (`xcrun swift-format lint --strict -r ...`); `check` chạy `lint` đầu tiên. Commit **chỉ đổi format** tách riêng (`I18.6: swift-format toàn repo`) sau commit cấu hình — để review dễ.
  - Cập nhật docs theo đường dẫn / tên mới: contracts.md (tiêu đề file các mục bị tách: ghi chú "I18: đã tách thành …"), plan.md §2 bảng module (dòng `Core` không còn in-memory store), scaffold.md (`project.yml` có asset + privacy), CLAUDE.md lệnh `make format` / `make lint`, README. decisions.md một dòng I18.
  - DoD: `make check` xanh (lint + build + `Prod Debug=0, Prod Release=0` + test), số test không giảm; `git log` của PR đúng thứ tự commit trên. Kiểm tay (user): icon Dev / QA / Prod hiện đúng trên simulator, banner notification có icon.

## Giai đoạn sau: app icon theo chuẩn iOS 26 (Icon Composer)

- [x] **I19: App icon nhiều lớp (Icon Composer) — Light / Dark / Clear / Tinted, Pokéball cố định, dải DEV / QA kín đáy.**
  - Đọc: I18.1 (icon hiện tại), scaffold.md (mục I18), `scripts/make-icons.swift`, các xcconfig (`ASSETCATALOG_COMPILER_APPICON_NAME`); HIG "App icons" (Icon Composer, layer, Liquid Glass).
  - Bối cảnh: I18 làm 3 `.appiconset` một ảnh phẳng, chưa có bản Dark / Tinted. Từ Xcode 26, Apple khuyên dùng file `.icon` (Icon Composer): icon gồm nhiều lớp, hệ thống tự dựng Default / Dark / Clear / Tinted + Liquid Glass; Xcode sinh ảnh phẳng cho iOS cũ (app tối thiểu iOS 18). Banner notification iOS luôn dùng app icon → không cần icon riêng.
  - **Hình học (toạ độ canvas 1024×1024, gốc trên-trái; CoreGraphics gốc dưới-trái thì tự đổi):**
    - **Pokéball luôn ở chính giữa, cùng cỡ, cùng vị trí ở cả Dev / QA / Prod và cả 4 kiểu hiển thị**: tâm `(512, 512)`, bán kính `300` (một hằng số trong script; không dời / thu nhỏ khi có dải). Nét Pokéball giữ như I18 (nửa trên `#7A2410`, nửa dưới trắng, viền + thanh ngang `#2A1410`, nút giữa).
    - **Dải DEV / QA**: hình chữ nhật nằm ngang, phủ **kín toàn bộ chiều ngang và từ `y = 683` (≈ 1/3 dưới) xuống tận mép dưới**; vẽ tràn ra ngoài canvas (vd. `x -64…1088`, `y 683…1088`) để sau khi bo góc / hiệu ứng kính không còn khe hở ở mép trái, phải, dưới. Dải đè lên phần dưới Pokéball (Pokéball không đổi chỗ). Màu dải `#1B2A41`, chữ trắng.
    - **Chữ** `DEV` / `QA`: căn giữa ngang (`x = 512`), căn giữa dọc **theo phần dải nhìn thấy** (tâm glyph tại `y ≈ 853`, đo bằng glyph bounds, không theo baseline); cỡ ~120pt đậm; toàn bộ khung chữ nằm trong vùng an toàn `x 232…792`, `y 750…956` (không bị cắt khi icon bo góc ~22% cạnh).
    - Prod: không có dải. Không có bản STG (iOS chỉ Dev / QA / Prod — decisions.md 2026-12-15).
  - **Làm:**
    - `scripts/make-icons.swift` xuất các lớp **nền trong suốt** 1024×1024: `ball.png` (dùng chung 3 bản), `band-dev.png`, `band-qa.png` (dải + chữ một lớp). Màu nền **không vẽ vào ảnh**, khai báo trong `icon.json`.
    - Tạo `App/AppIcon.icon`, `App/AppIcon-Dev.icon`, `App/AppIcon-QA.icon` (thư mục `icon.json` + `Assets/`). Nền Light `#BE1E37`; nền Dark `#4A0808` (Pokéball không đổi); Clear / Tinted để hệ thống tự dựng từ các lớp. **`icon.json` không có đặc tả công khai**: dựng theo file mẫu do Icon Composer (Xcode → Open Developer Tool → Icon Composer) tạo ra; script sinh luôn `icon.json` để chạy lại là đủ.
    - Xoá 3 `.appiconset` cũ (giữ `AccentColor` trong `Assets.xcassets`). xcconfig giữ tên `AppIcon-Dev` / `AppIcon-QA` / `AppIcon`. Kiểm xcodegen đưa `.icon` vào target như một file (không phải thư mục nguồn) — cần thì khai `type`/`buildPhase: resources` trong `project.yml`; xác nhận app build ra có icon (`Assets.car` / `CFBundleIcons` trong Info.plist).
    - **Phương án dự phòng** (chỉ khi `.icon` không build được với xcodegen / Xcode 27): giữ `.appiconset`, mỗi bộ 3 ảnh `any` / `dark` / `tinted` (iOS 18 format, `appearances: luminosity`) cùng hình học ở trên; ghi lý do vào decisions.md.
    - Cập nhật scaffold.md (mục I18 → icon dạng `.icon`), README (cách sinh lại icon), decisions.md một dòng I19.
  - DoD: `make check` xanh (số test không giảm, `Prod Debug=0, Prod Release=0`). Agent tự kiểm trên simulator iOS 26+: chụp màn Home bản Dev / QA / Prod ở Light và Dark (`xcrun simctl ui booted appearance dark`), Pokéball cùng chỗ ở 3 bản, dải kín tới mép, chữ không bị cắt; nếu máy có runtime iOS 18 thì build chạy thấy icon. Kiểm tay (user): Home Screen → Customize → Tinted / Clear vẫn ra icon rõ; banner notification (con bọ → Notification) có icon mới.

## Giai đoạn sau: đổi domain backend

- [x] **I20: `BASE_URL` sang domain `pokepoke-khang.duckdns.org`.** Dev `dev.pokepoke-khang.duckdns.org`, QA `qa.pokepoke-khang.duckdns.org`, Prod `pokepoke-khang.duckdns.org`; sửa 3 xcconfig, test / fixture / preview, file `.apns`, README và docs. Ba tên cũ không còn phân giải.

## Giai đoạn sau: cổng phiên bản app (backend B23)

- [x] **I21: Phiên bản app tối thiểu (api.md §12).** Đọc: api.md §7, §8, §12; contracts.md §12. Mọi request gửi `X-App-Platform: ios` + `X-App-Version`; lúc mở app gọi `GET v1/app-config?platform=ios` (không chặn UI, lỗi bỏ qua); bản < `minVersion` hoặc bất kỳ `426 update_required` → màn "Vui lòng cập nhật" chặn toàn app (không đăng xuất, không xóa dữ liệu, không retry); bản < `latestVersion` → banner đóng được. Test: so version, header, 426, app-config lỗi, banner, UI test với backend giả.

## Phase 3: quiz, credit, chatbot, kho quà, thanh toán, tin in-app

**Chạy song song với backend và Android, bắt đầu khi user yêu cầu.** Đọc trước mọi task: [phase3.md](phase3.md) và mục api.md ghi trong task (`../pokepoke-backend/docs/api.md`).

- Một task bắt đầu được khi task backend trong ngoặc (`Bxx`) đã review xong (chưa cần merge / chạy trên dev): test bằng stub và JSON mẫu của api.md, **không** làm lớp mock trong app. Kiểm với API thật ở task cuối mỗi đợt.
- Android gặp chỗ hợp đồng sai thì sửa api.md trước, iOS viết theo bản đã sửa.
- Máy dùng chung với Android: viết code song song được, nhưng **mỗi lúc chỉ một bên chạy check đầy đủ** (`make check-fast` / `make check` hoặc lệnh "Giống CI" của Android), để UI test không bị timeout.
- Chạy `make check` đầy đủ ở task cuối mỗi đợt: I26, I27, I28, I29 (và I30 khi làm), I34, I35; thêm I25 vì gắn framework mới.

DoD chung như đầu file; thêm: cờ tắt thì app như trước phase này.

### Đợt 0: nền

- [x] **I22: Tính năng bật/tắt.** *(Cần B25.)* Đọc: phase3.md §1, §2; api.md §13. Header `X-Installation-Id`, `FeatureFlagsStore`, `403 feature_disabled`, route sau cờ, ép cờ trong debug tool.
  Test: chưa có bản lưu → tắt hết; mất mạng dùng bản lưu; đăng nhập / đăng xuất tải lại; key lạ; không gọi lại trong 5 phút; cờ tắt khi đang ở trong màn; installation ID cũ không đổi.
- [x] **I23: Credit trong màn Me.** *(Cần B26.)* Đọc: phase3.md §2; api.md §14. `CreditStore`, hàng trong tab Me, màn lịch sử phân trang, deeplink `me/credit`.
  Test: đủ trạng thái, phân trang, `isStale`, lý do lạ, đăng xuất xóa bản lưu, cờ tắt thì ẩn.
- [x] **I24: Gửi sự kiện.** *(Cần B27.)* Đọc: phase3.md §2; api.md §15. `EventTracker`, hàng chờ SwiftData, `X-Session-Id`, công tắc trong tab Me, `PrivacyInfo.xcprivacy`.
  Test: như T38 của Android (phiên mới, user cũ gửi không Bearer, hàng đầy, `400` xóa, `401` / `5xx` giữ, tắt công tắc xóa hàng chờ).
- [x] **I25: Nhúng thử màn CMP.** *(Cần C01 của `pokepoke-crossplatform`; chưa có thì bỏ qua, phải xong trước I29.)* Đọc: phase3.md §4. Ghi `decisions.md`: dung lượng app, thời gian build tăng bao nhiêu, cách gọi hàm bất đồng bộ giữa Swift 6 và Kotlin, cuộn và chữ có khác lạ không.
- [ ] **I26: Kiểm tay đợt 0** theo "Nghiệm thu đợt 0" trong `docs/tasks.md` của repo Android, sửa chỗ lệch. *(Hoãn: làm sau, khi backend dev đã deploy xong; I26a trở đi không chờ.)*

### Đợt 1 đến 3

- [x] **I26a: Tab Explore.** Đọc: phase3.md §3; api.md §22. `AppTab.explore`, `FeatureExplore`, deeplink `explore`. Test: chưa đăng nhập vẫn xem được; bấm thẻ → sheet Login → vào thẳng màn đích; đóng sheet ở lại Explore; ẩn thẻ / ẩn tab theo cờ; iPad.
- [x] **I27: Quiz.** *(Cần B28, B29.)* Đọc: phase3.md §3; api.md §16. Test: đủ `Phase`; bấm nhanh hai nút chỉ gửi một; thử lại cùng lựa chọn; đếm ngược về 0; số dư cập nhật.
- [x] **I28: Chatbot.** *(Cần B31.)* Đọc: phase3.md §3; api.md §17. Nút nổi, màn chat, đủ 7 loại bubble, hết credit. Test: giải mã từng bubble từ JSON của api.md; bubble lạ; thử lại giữ `messageId`; `context` gửi tiếp; đăng nhập xong vào thẳng chat.
- [x] **I29: Kho quà (CMP).** *(Cần B33, I25, C02, C03.)* Đọc: phase3.md §4; api.md §18. Test: hủy request khi đóng; đường dẫn ngoài danh sách bị từ chối; mất phiên; số dư trong Me đổi sau khi đổi quà.
- [x] **I30: Bộ sưu tập (Flutter), đợt 3b.** *(Cần B33, F01.)* Đọc: phase3.md §4; api.md §18.4. Ghi so sánh CMP và Flutter vào `decisions.md`.

### Đợt 4: thanh toán và gói

> Kể cả I30, I32–I35: đặt file theo plan.md §4.1 (cây từ I31e). Mọi thứ của một tính năng ở `Features/Feature<X>/{Domain,Data,Presentation}` (target `<X>Domain`, `<X>Data`, `Feature<X>`; thêm vào `features` trong `Package.swift`); feature khác chỉ dùng `<X>Domain`. `Business` chỉ cho Pokémon. I32 (subscription) → `FeaturePayment`; I33 / I34 (giao diện, icon) → `FeatureAppearance`; I35 (tin in-app) → `FeatureInAppMessage`; I30 → `FeatureCollection` + `Embedded/CollectionHost`, dùng lại `Embedded/Shared`. Mỗi file một kiểu chính, fake mới ở `TestSupport/Fakes/`. Màn mới được push = View tự giữ ViewModel + `make<X>ViewModel()` ở `AppContainer+ViewModels` + một nhánh trong `RootView.destination` (I31f); repository mới thêm vào `Repositories`.

- [x] **I31: Nạp credit + lịch sử giao dịch.** *(Cần B35, B36.)* Đọc: phase3.md §5; api.md §19.1, §19.2, §19.4. Test: Done và vuốt xuống đều hỏi server; tự đóng trang khi có kết quả; app bị tắt giữa chừng; `processing`; bấm mua hai lần chỉ tạo một.
- [x] **I31a: Sắp xếp lại cấu trúc file.** Thư mục theo tính năng ở `Domain` / `AppData`, mỗi file một kiểu chính, view con ở `Components/`, một fake một file; không đổi hành vi (plan.md §4.1).
- [x] **I31b: Nhóm target Core / Common / Business / Features / App.** Đưa hiểu biết về app ra khỏi `Core` (`HTTPErrorRules`, target `AppCommon`), `AppData` chia `Remote` / `Local` / `Repository`, `Domain` chia `Model` / `Repository`; `make lint` kiểm luật nhóm; không đổi hành vi (plan.md §4.1).
- [x] **I31c: Bỏ nhóm `Common`, tách `Core`, đưa dữ liệu riêng về feature.** Không đổi hành vi. Đọc: plan.md §4, §4.1; CLAUDE.md "Cấu trúc thư mục".
  - `Core/{Types,Storage,Networking}`; `DesignSystem`, `Localization`, `Navigation` thẳng dưới `Sources/`; `Business/{Domain,AppData,SharedState}`; bỏ `AppCommon` (→ `AppData/Shared/Backend`, `AppShell`); `Embedded/RewardsHost`; `FeatureStore` → `FeatureShop`.
  - Quiz và Chat chia ba target `Domain` / `Data` / `Presentation` trong thư mục feature.
  - `check-structure.sh` theo cây mới. Giữ nguyên module của `@Model`, khóa UserDefaults / Keychain / JSON.
- [x] **I31d: `Business/Data`, `Embedded/Shared`, view chung về `DesignSystem`.** Không đổi hành vi. Thư mục `Business/AppData` → `Business/Data` (module vẫn `AppData`); `AppShell/Rewards` → `Embedded/Shared`; `AdaptiveSplit`, `ChatButton`, `ChatButtonPlacement` → `DesignSystem/Components`.
- [x] **I31e: `Domain` / `Data` về từng feature.** Không đổi hành vi. `Business` chỉ còn Pokémon; quy ước server thành module `ServerRules`; bỏ `SharedState`; mỗi feature có SwiftData một store riêng; mọi feature có màn dùng `Presentation/`, từ hai màn mỗi màn một thư mục. Đọc: plan.md §4, §4.1; CLAUDE.md "Cấu trúc thư mục".
- [x] **I31f: Sắp xếp lại `AppShell`.** Không đổi hành vi. View của màn push tự giữ ViewModel (bỏ `Screens/`); tách `AppLifecycle`, `LinkOpener`, `AppContainer+ViewModels`, `Repositories`; `RewardsScreen` → `Rewards/`; `make lint` kiểm cây `AppShell`. Đọc: plan.md §4.1; CLAUDE.md "Cấu trúc thư mục".
- [x] **I31g: Đưa `AppShell` ra thẳng dưới `Sources/`.** Không đổi hành vi. Bỏ nhóm `App` (chỉ có một thư mục con, trùng tên App target ở gốc repo); test ở `Tests/AppShellTests`, chia thư mục như `AppShell`; thẻ trả lời của chatbot vào `Components/Bubbles/`; `make lint` kiểm cả thư mục test. Đọc: plan.md §4.1.
- [x] **I31h: Gom phần nối trang đa nền tảng vào `AppShell/CrossPlatform/`.** Không đổi hành vi. `RewardsScreen` → `EmbeddedPageScreen` (`Embedded/Shared`) dùng chung cho mọi trang; I30 thêm `AppContainer+Collection.swift` cạnh `AppContainer+Rewards.swift`. Thêm `EmbeddedSharedTests`. Đọc: plan.md §4.1.
- [x] **I31i: Tách nghĩa `Store` / `Shop`, bỏ chỗ khó hiểu.** Không đổi hành vi. Tính năng cửa hàng đặt tên `Shop` ở mọi chỗ (`ShopRepository`, `ShopCatalog`, `ShopTransaction`, `Route.shop`, chuỗi `shop_*`); `…Store` chỉ còn là object giữ trạng thái / nơi lưu dữ liệu. Bốn relay → `HTTPClientHandlers`; bỏ `AppClock`, bỏ đoạn xóa `default.store`; `makeContainer` ra file riêng. Đọc: CLAUDE.md (Store và Shop).
- [x] **I32: Gói subscription.** *(Cần B37.)* Đọc: phase3.md §5; api.md §19.3. Test: đủ 4 trạng thái, hủy / nối lại / đổi gói, chế độ test, quyền lợi lạ.
- [x] **I33: Avatar, khung, giao diện theo hệ.** *(Cần B38.)* Đọc: phase3.md §6; api.md §20. Test: `effective` khác `selected`; id lạ; tương phản mọi bộ màu; đăng xuất về mặc định.
- [x] **I34: Đổi icon app.** *(Cần B38.)* Đọc: phase3.md §6. Test: không gọi API khi icon không đổi; hết gói về mặc định; id lạ. Kiểm tay: 3 cấu hình, Dev / QA có dải nhãn trên mọi icon.

### Đợt 5: tin in-app

- [x] **I35: Tin in-app + tùy chọn nhận tin.** *(Cần B41.)* Đọc: phase3.md §7; api.md §21.1–21.3. Test: màn cấm; 1 tin mỗi lần mở app; ảnh lỗi; hết hạn; tắt theo dõi vẫn gửi `shown`; gửi bù khi có mạng.

- [x] **I36: Icon thống nhất, dòng "mô phỏng" dưới tiêu đề, thẻ Explore gọn, bỏ cờ `cross_platform_demo`.** Đọc: screens.md §8, §16.
- [x] **I37: Trang Credit gộp số dư, nạp và lịch sử; Me ba hàng; bỏ deeplink `store`; icon credit là Poké Ball vàng.** Đọc: screens.md §11, §16, navigation.md §2.
- [x] **I38: đổi tên `FeatureShop` → `FeaturePayment` (chỉ đổi tên).**
- [x] **I39: đường dẫn API thanh toán gom vào `v1/payments/*` (backend B50).**
- [x] **I40: đổi tên `profile` → `me` (tab, feature, deeplink chung một tên); luật không migration.**
- [x] **I41: chia thư mục `DesignSystem` (chỉ chuyển file).**
- [x] **I42: đổi tên `InApp` → `InAppMessage`, cờ `inapp` → `inapp_message`; Fix I37: dòng phụ ở Me thẳng tên hàng.**
- [x] **I43: `Business/Pokemon/{Domain,Data}`, target `PokemonDomain` / `PokemonData`.**
- [x] **I44: lịch sử credit thành trang riêng; lịch sử thanh toán hai phần (Nạp credit | Gói); thẻ Explore cả thẻ là nút.**
- [x] **I45: màn gói: gói hiện tại gọn, hai gói cạnh nhau trong một bảng.**
- [x] **I46: đổi `chat` thành `chatbot` ở mọi nơi (backend B55).**
- [x] **I47: thư viện giao diện mới: `PokePokeRewards` 0.4.1, `PokePokeCollection` 0.2.1.**
- [x] **I48: nhãn công nghệ trên hai trang cho người test (Dev / QA); thư viện 0.5.0 và 0.3.0.**
- [x] **I49: bỏ phần "chưa thanh toán xong / tiếp tục / kiểm tra lại"; chỉ còn dòng "đang xử lý" và thông báo thành công (backend B57).**
- [x] **I50: thanh toán thành công và lỗi mua là alert gốc của hệ thống, không còn hàng trong trang.**
- [x] **I51: màu mới cho giao diện mặc định và Fire; app đưa màu vào hai trang cross (rewards 0.6.0, collection 0.4.0).** Cùng việc với Android T76.

## Hợp đồng API và widget

> Kế hoạch 2026-12-31, **chưa bắt đầu code: chờ user nói làm.** Hai task độc lập nhau.

- [ ] **I52: Mẫu JSON lấy từ hợp đồng chung.** *(Cần backend B58, B59.)* Đọc: `../pokepoke-backend/docs/contract.md`. Thư mục `contract/` (mẫu + `VERSION`), script chép và `--check`; thay `Fixtures/backend_*.json` và JSON hợp lệ viết trong test. Test: mọi mẫu của endpoint app gọi được giải mã bằng DTO thật và so giá trị; body gửi đi bằng mẫu request; mẫu không dùng phải nằm trong danh sách bỏ qua; đổi tên một field trong mẫu thì test đỏ.
- [ ] **I53: Widget "Pokémon hôm nay".** Đọc: [widget.md](widget.md). Extension WidgetKit, hai cỡ, bấm mở Details. Test: bảng ngày → id dùng chung với Android (T80); đủ 4 trạng thái; mục timeline hết hạn đúng 0 giờ, kể cả ngày đổi giờ mùa hè; đúng URL khi bấm. Thử tay trên simulator iPhone 17: hai cỡ, sáng / tối / tinted.

## Đo tốc độ

> Kế hoạch 2026-12-31, **chưa bắt đầu code: chờ user nói làm.** Đi cùng Android T78, T79. Không phụ thuộc I52, I53.

- [ ] **I54: Đo mở app và cuộn Home.** Đọc: [performance.md](performance.md). Target và scheme đo riêng (QA Release), `make perf`, signpost tới khi Home có danh sách. Xong khi: chạy được trên simulator iPhone 17, bảng số ghi vào performance.md §5 (ghi rõ là simulator), `make check` không chạy phần đo.
- [ ] **I55: Đo mở trang quiz / CMP / Flutter.** *(Sau I54. Cần iPhone thật, slice máy thật của `PokePokeRewards` ở mục "Để sau", ký app, user đăng nhập tay và bật cờ trên qa.)* Đọc: performance.md §3–§4. Việc đầu tiên: tìm sự kiện "đã vẽ khung đầu" của CMP và Flutter. Xong khi: có bảng số trên máy thật và kết luận trang nào chậm, chậm ở bước nào.

## Để sau

- **Chưa build được cho máy thật:** `PokePokeRewards.xcframework` chỉ có slice `ios-arm64-simulator`. Sửa: build lại ở `pokepoke-crossplatform` kèm `iosArm64` rồi chép sang. User đã quyết để sau; simulator phải chạy được.

## Phụ lục A — Test mẫu (đã chạy thử)

### `Tests/CoreTests/AppErrorTests.swift`

```swift
import Foundation
import Testing
@testable import Core

@Test("any error maps to AppError")
func mapping() {
    #expect(AppError(URLError(.notConnectedToInternet)) == .noConnection)
    #expect(AppError(URLError(.timedOut)) == .noConnection)
    #expect(AppError(URLError(.cancelled)) == .cancelled)
    #expect(AppError(CancellationError()) == .cancelled)
    #expect(AppError(AppError.notFound) == .notFound)
    #expect(AppError(NSError(domain: "x", code: 1)) == .unknown)
    #expect(AppError.server(status: 401, code: nil).isUnauthorized)
}

@Test("appErrorOf turns a thrown error into AppError")
func appErrorOfMaps() async {
    await #expect(throws: AppError.noConnection) {
        try await appErrorOf { throw URLError(.notConnectedToInternet) }
    }
}

@Test("settings persist to the store")
@MainActor func settingsPersist() {
    let store = InMemoryKeyValueStore()
    let settings = AppSettings(store: store)
    #expect(!settings.onboardingCompleted)
    settings.onboardingCompleted = true
    #expect(store.string("onboarding.completed") == "true")
    #expect(AppSettings(store: store).onboardingCompleted)
}
```

### `Tests/LocalizationTests/L10nTests.swift`

```swift
import Core
import Foundation
import Testing
@testable import Localization

@Test("looks up both languages with arguments")
func lookup() {
    #expect(L10n.string("home_tab", language: "en") == "Home")
    #expect(L10n.string("home_tab", language: "vi") == "Trang chủ")
    #expect(L10n.string("home_search_not_found", language: "en", ["abc"]) == "No Pokémon named \"abc\"")
    #expect(L10n.string("ui_error_server_message", language: "en", [503]).contains("503"))
}

@Test("error text uses the server code when known")
func errorText() {
    #expect(AppError.noConnection.title(language: "en") == "No connection")
    #expect(AppError.server(status: 409, code: "favourite_limit_reached").message(language: "en")
            == L10n.string("error_favourite_limit_reached_message", language: "en"))
    #expect(AppError.server(status: 500, code: "something_new").title(language: "en") == "Server error")
}

@Test("every key has a non-empty English and Vietnamese value")
func allKeysTranslated() throws {
    func table(_ language: String) throws -> [String: String] {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        let url = URL(fileURLWithPath: path).appendingPathComponent("Localizable.strings")
        return try #require(NSDictionary(contentsOf: url) as? [String: String])
    }
    let en = try table("en"), vi = try table("vi")
    #expect(en.count > 100)
    #expect(Set(en.keys) == Set(vi.keys))
    #expect(en.values.allSatisfy { !$0.isEmpty } && vi.values.allSatisfy { !$0.isEmpty })
}
```

### `Tests/NetworkingTests/HTTPClientTests.swift`

```swift
import Core
import Foundation
import Testing
import TestSupport
@testable import Networking

actor TokenLog { var tokens: [String] = []; func add(_ t: String) { tokens.append(t) } }

func makeClient(_ transport: FakeTransport, token: String? = "abc", log: TokenLog = TokenLog()) throws -> HTTPClient {
    HTTPClient(baseURL: try #require(URL(string: "https://example.com/")), transport: transport,
               headers: { ClientHeaders.make(language: "vi", deviceName: "iPhone 17 (Simulator)") },
               token: { token }, onUnauthorized: { await log.add($0) })
}

@Test("401 with a token calls onUnauthorized and throws server error")
func unauthorized() async throws {
    let transport = FakeTransport()
    transport.on("GET v1/me", .json(status: 401, body: #"{"error":{"code":"unauthorized","message":"x"}}"#))
    let log = TokenLog()
    let client = try makeClient(transport, log: log)
    await #expect(throws: AppError.server(status: 401, code: "unauthorized")) { try await client.send(HTTPRequest(.get, "v1/me")) }
    #expect(await log.tokens == ["abc"])
    let sent = try #require(transport.requests.first)
    #expect(sent.value(forHTTPHeaderField: "Authorization") == "Bearer abc")
    #expect(sent.value(forHTTPHeaderField: "Accept-Language") == "vi")
}

@Test("404, offline and bad JSON map to AppError")
func errors() async throws {
    let transport = FakeTransport()
    transport.on("GET v1/pokemon/9999", .json(status: 404, body: "{}"))
    transport.on("GET v1/offline", .failure(.notConnectedToInternet))
    transport.on("GET v1/bad", .json(status: 200, body: "not json"))
    let client = try makeClient(transport, token: nil)
    await #expect(throws: AppError.notFound) { try await client.send(HTTPRequest(.get, "v1/pokemon/9999")) }
    await #expect(throws: AppError.noConnection) { try await client.send(HTTPRequest(.get, "v1/offline")) }
    await #expect(throws: AppError.invalidData) { try await client.send(HTTPRequest(.get, "v1/bad"), as: [Int].self) }
}

@Test("device name keeps printable ASCII only")
func deviceName() {
    #expect(ClientHeaders.deviceName(environment: ["SIMULATOR_DEVICE_NAME": "iPhone 17"], model: "iPhone") == "iPhone 17 (Simulator)")
    #expect(ClientHeaders.deviceName(environment: [:], model: "  ") == "iPhone")
}
```

### `Tests/AppDataTests/CacheRecordsTests.swift`

```swift
import Domain
import Foundation
import Testing
@testable import AppData

@Test("detail record round-trips through JSON, unknown keys stay unknown")
func detailRoundTrip() throws {
    let url = try #require(URL(string: "https://dev.pokepoke-khang.duckdns.org/images/thumb/1.png"))
    let s = PokemonSummary(id: 1, name: "bulbasaur", imageURL: url, thumbnailURL: url)
    let s2 = PokemonSummary(id: 2, name: "ivysaur", imageURL: url, thumbnailURL: url)
    let detail = PokemonDetail(
        summary: s, heightDecimeters: 7, weightHectograms: 69, baseExperience: nil,
        types: [.grass, .unknown], abilities: [PokemonAbility(name: "overgrow", isHidden: false)],
        stats: [PokemonStat(type: .specialAttack, baseValue: 65)],
        evolutionChain: EvolutionStage(pokemon: s, condition: nil, evolvesTo: [
            EvolutionStage(pokemon: s2, condition: EvolutionCondition(trigger: .levelUp, minLevel: 16, item: nil), evolvesTo: []),
        ]))
    let decoded = try JSONDecoder().decode(PokemonDetailRecord.self, from: JSONEncoder().encode(PokemonDetailRecord(detail)))
    #expect(decoded.model == detail)
}
```

### `Tests/AppStateTests/FavouritesStoreTests.swift`

```swift
import AppState
import Core
import Domain
import Testing
import TestSupport

@MainActor
struct FavouritesStoreTests {
    let repository = FakeFavouritesRepository()

    @Test("toggle adds optimistically and keeps it on success")
    func addSucceeds() async throws {
        let store = FavouritesStore(repository: repository)
        let added = try await store.toggle(Fixtures.summary(25))
        #expect(added)
        #expect(store.isFavourite(25))
        #expect(repository.added == [25])
    }

    @Test("failed add is rolled back, 401 is not")
    func addFails() async {
        let store = FavouritesStore(repository: repository)
        repository.addError = .server(status: 409, code: "favourite_limit_reached")
        await #expect(throws: AppError.server(status: 409, code: "favourite_limit_reached")) {
            try await store.toggle(Fixtures.summary(25))
        }
        #expect(!store.isFavourite(25))

        repository.addError = .server(status: 401, code: "unauthorized")
        _ = try? await store.toggle(Fixtures.summary(26))
        #expect(store.isFavourite(26))      // SessionStore sẽ clear() cả list
    }

    @Test("failed remove puts the item back at its place")
    func removeFails() async throws {
        repository.fetchResult = .success([Fixtures.favourite(1, at: 3), Fixtures.favourite(2, at: 2), Fixtures.favourite(3, at: 1)])
        let store = FavouritesStore(repository: repository)
        await store.sync()
        repository.removeError = .noConnection
        await #expect(throws: AppError.noConnection) { try await store.remove(pokemonId: 2) }
        #expect(store.items.map(\.pokemon.id) == [1, 2, 3])
    }

    @Test("overlapping syncs share one request")
    func singleFlight() async {
        let store = FavouritesStore(repository: repository)
        async let first: Void = store.sync()
        async let second: Void = store.sync()
        _ = await (first, second)
        #expect(repository.fetchCount == 1)
        #expect(store.syncState == .synced)
    }

    @Test("clear during a sync drops the late result")
    func clearWins() async {
        repository.fetchResult = .success([Fixtures.favourite(1)])
        let store = FavouritesStore(repository: repository)
        let sync = Task { await store.sync() }
        while store.syncState != .syncing { await Task.yield() }     // request đang bay
        await store.clear()
        await sync.value
        #expect(store.items.isEmpty)
        #expect(repository.clearCount == 1)
    }
}
```

### `Tests/AppStateTests/SessionStoreTests.swift`

```swift
import AppState
import Core
import Domain
import Testing
import TestSupport

@MainActor
struct SessionStoreTests {
    @Test("login stores the session and syncs favourites")
    func login() async throws {
        let auth = FakeAuthRepository()
        auth.loginResult = .success(Fixtures.session())
        let favouritesRepo = FakeFavouritesRepository()
        let store = SessionStore(auth: auth, favourites: FavouritesStore(repository: favouritesRepo))
        try await store.login(googleIdToken: "g")
        #expect(store.isLoggedIn)
        for _ in 0..<20 where favouritesRepo.fetchCount == 0 { await Task.yield() }
        #expect(favouritesRepo.fetchCount == 1)
    }

    @Test("rejected Google token throws and stays logged out")
    func loginRejected() async {
        let auth = FakeAuthRepository()
        auth.loginResult = .failure(.server(status: 401, code: "invalid_google_token"))
        let store = SessionStore(auth: auth, favourites: FavouritesStore(repository: FakeFavouritesRepository()))
        await #expect(throws: AppError.server(status: 401, code: "invalid_google_token")) {
            try await store.login(googleIdToken: "g")
        }
        #expect(!store.isLoggedIn)
    }

    @Test("401 for the current token signs out once, stale token is ignored")
    func unauthorized() async {
        let auth = FakeAuthRepository(session: Fixtures.session(), token: "t1")
        let favouritesRepo = FakeFavouritesRepository()
        let store = SessionStore(auth: auth, favourites: FavouritesStore(repository: favouritesRepo))
        await store.handleUnauthorized(token: "old")
        #expect(store.isLoggedIn)
        await store.handleUnauthorized(token: "t1")
        await store.handleUnauthorized(token: "t1")
        #expect(!store.isLoggedIn)
        #expect(auth.clearCount == 1)
        #expect(favouritesRepo.clearCount == 1)
    }

    @Test("logout tells the server then clears local data")
    func logout() async {
        let auth = FakeAuthRepository(session: Fixtures.session(), token: "t1")
        let store = SessionStore(auth: auth, favourites: FavouritesStore(repository: FakeFavouritesRepository()))
        await store.logout()
        #expect(!store.isLoggedIn)
        #expect(auth.logoutCount == 1)
    }
}
```

### `Tests/NavigationTests/RouterTests.swift`

```swift
import Foundation
import Testing
@testable import Navigation

final class Flags { var loggedIn = false; var onboarded = true }

func makeRouter(_ flags: Flags) -> Router {
    Router(isLoggedIn: { flags.loggedIn }, isOnboardingCompleted: { flags.onboarded })
}

@Test("route that needs login opens the login sheet, then continues")
func loginGate() {
    let flags = Flags()
    let router = makeRouter(flags)
    router.show(.details(pokemonId: 25), in: .home)
    #expect(router.isLoginPresented)
    #expect(router.homePath.isEmpty)
    flags.loggedIn = true
    router.loginSucceeded()
    #expect(!router.isLoginPresented)
    #expect(router.homePath == [.details(pokemonId: 25)])
}

@Test("dismissing login drops the pending destination")
func loginDismissed() {
    let flags = Flags()
    let router = makeRouter(flags)
    router.open(.init(tab: .me, routes: [.sessions]))
    #expect(router.selectedTab == .me)
    router.loginDismissed()
    flags.loggedIn = true
    router.loginSucceeded()
    #expect(router.mePath.isEmpty)
}

@Test("deeplink before onboarding waits for it")
func deeplinkAfterOnboarding() {
    let flags = Flags()
    flags.onboarded = false
    flags.loggedIn = true
    let router = makeRouter(flags)
    router.open(.init(tab: .favourite))
    #expect(router.selectedTab == .home)
    flags.onboarded = true
    router.onboardingFinished()
    #expect(router.selectedTab == .favourite)
}

@Test("show replaces the path, push appends")
func showAndPush() {
    let flags = Flags()
    flags.loggedIn = true
    let router = makeRouter(flags)
    router.show(.details(pokemonId: 1), in: .home)
    router.push(.details(pokemonId: 2))
    #expect(router.homePath == [.details(pokemonId: 1), .details(pokemonId: 2)])
    router.show(.details(pokemonId: 7), in: .home)
    #expect(router.homePath == [.details(pokemonId: 7)])
}

@Test("deeplink table")
func deeplinks() throws {
    func destination(_ text: String) throws -> Router.Destination? {
        let link = DeepLinkParser.parse(try #require(URL(string: text)), scheme: "pokepoke-dev")
        return link.flatMap(DeepLinkParser.destination(for:))
    }
    #expect(try destination("pokepoke-dev://") == .init(tab: .home))
    #expect(try destination("POKEPOKE-DEV://Favourite/") == .init(tab: .favourite))
    #expect(try destination("pokepoke-dev://me/sessions?x=1") == .init(tab: .me, routes: [.sessions]))
    #expect(try destination("pokepoke-dev://pokemon/25") == .init(tab: .home, routes: [.details(pokemonId: 25)]))
    #expect(try destination("pokepoke-dev://pokemon/0") == nil)
    #expect(try destination("pokepoke-dev://pokemon/abc") == nil)
    #expect(try destination("pokepoke://pokemon/25") == nil)
}
```

### `Tests/DesignSystemTests/DesignSystemTests.swift`

```swift
import Testing
@testable import DesignSystem

@Test("grid adapts its columns") func grid() { #expect(pokemonGridColumns.count == 1) }
```

Các test còn lại nằm cạnh code của chúng: `PokemonRepositoryTests`, `AccountRepositoryTests` (contracts.md §6.9), `AppContainerTests` (contracts.md §9), `OnboardingViewModelTests`, `LoginViewModelTests`, `HomeViewModelTests` (screens.md §2–§4).

