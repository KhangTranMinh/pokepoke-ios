# Điều hướng, deeplink, notification

> Code `Router` / `DeepLinkParser`: [contracts.md](contracts.md) §7. `AppContainer`: contracts.md §9. File này: mô hình, luật, `RootView` (đã chạy thử), deeplink, notification.

## 1. Mô hình

| Thành phần | Cách làm | Ai điều khiển |
|---|---|---|
| Tab Home / Explore / Favourite / Me (Explore ẩn khi không có thẻ) | `TabView(selection: $router.selectedTab)` + `.tabViewStyle(.sidebarAdaptable)` (iPad: thanh tab nổi, đổi được thành sidebar) | `router.selectedTab` |
| Màn trong tab | Mỗi tab một path `[Route]` (`router.homePath`, `explorePath`, `favouritePath`, `mePath`). `Route`: `.details(pokemonId:)`, `.sessions`, `.creditHistory` (sau cờ `credit_balance`), `.quiz` (sau cờ `quiz`), `.chat` (sau cờ `chatbot`), `.shop` (sau cờ `topup`), `.subscription` (sau cờ `subscription`), `.appearance` (sau cờ `appearance`), `.transactions` (không cờ), `.rewards` / `.rewardsCart` (sau cờ `rewards`, kho quà / giỏ) | `router.show` / `push` / `open` |
| iPad | Tab Home, Favourite: `NavigationSplitView` — cột trái là màn gốc, cột phải là `path[0]` (Details) và các màn push tiếp. Tab Explore, Me: `NavigationStack`. Màn push trong tab Explore ẩn thanh tab | `AdaptiveSplit` tự chọn theo `horizontalSizeClass` |
| Onboarding | `.fullScreenCover` hiện khi `!settings.onboardingCompleted` | `OnboardingViewModel.finish()` đặt `onboardingCompleted = true` |
| Login | `.sheet(isPresented: $router.isLoginPresented)` | `Router` mở khi cần đăng nhập; `LoginViewModel` gọi `loginSucceeded()` / `loginDismissed()` |

ViewModel **không** tự đổi path: luôn gọi hàm của `Router`.

**Tab ẩn** (`Router.isTabAvailable`; hiện chỉ Explore, khi không còn thẻ nào): đang đứng ở đó → về Home, không báo; mở bằng deeplink → Home + alert `featureflag_paused`. Đích cần đăng nhập khi chưa đăng nhập: giữ tab đang xem, hiện Login, cờ xét sau đăng nhập.

| Hàm `Router` | Dùng khi | Kết quả |
|---|---|---|
| `show(route, in: tab)` | bấm item ở màn gốc (Home, Favourite) | chọn tab, `path = [route]` (iPad: cột phải đổi sang item mới) |
| `push(route)` | bấm trong màn con (stage tiến hóa ở Details), Me → Sessions | thêm vào path tab đang chọn |
| `open(Destination)` | deeplink, notification | chọn tab + đặt cả path; chưa xong onboarding → để dành tới `onboardingFinished()` |
| `presentLogin()` | nút "Đăng nhập" ở Favourite / Me | mở sheet, không có đích chờ |

**Luật đăng nhập** (giống Android): `Route.details`, `.sessions`, `.creditHistory`, `.quiz`, `.chat`, `.shop`, `.subscription`, `.appearance`, `.transactions`, `.rewards` và `.rewardsCart` cần đăng nhập. Mở khi chưa đăng nhập → path dừng trước route đó, sheet Login hiện; đăng nhập xong (`loginSucceeded`) → mở đủ đích; đóng sheet (`loginDismissed`, nút X hoặc vuốt xuống) → bỏ đích.

Ví dụ (test mẫu `AppShellTests.coldStart`, đã chạy thử): app chưa onboarding, mở bằng `pokepoke-dev://pokemon/25` → Onboarding (link để dành) → Skip → sheet Login (tab Home, path rỗng) → đăng nhập → Details #25.

## 2. Deeplink

| Path | Đích | Cần đăng nhập |
|---|---|---|
| (rỗng), `home` | tab Home, path rỗng | không |
| `explore` | tab Explore, path rỗng; tab đang ẩn → Home + alert | không |
| `quiz` | tab Explore, `[.quiz]`; cờ tắt → Home + alert | **có** |
| `rewards`, `rewards/cart` | tab Explore, `[.rewards]` / `[.rewardsCart]`; cờ tắt → Home + alert | **có** |
| `chat` | tab Home, `[.chat]`; cờ tắt → Home + alert | **có** |
| `store` | tab Me, `[.shop]`; cờ tắt → Home + alert | **có** |
| `store/subscription` | tab Me, `[.subscription]`; cờ tắt → Home + alert | **có** |
| `favourite` | tab Favourite | không (tab tự hiện nút đăng nhập) |
| `me` | tab Me | không |
| `me/sessions` | tab Me, `[.sessions]` | **có** |
| `me/credit` | tab Me, `[.creditHistory]`; cờ tắt → Home + alert | **có** |
| `pokemon/{id}` (id nguyên dương) | tab Home, `[.details(pokemonId: id)]` | **có** |
| khác | bỏ qua (giữ màn hiện tại) | — |

- Không phân biệt hoa thường, bỏ `/` cuối, bỏ query. Chỉ nhận scheme của bản đang chạy (`AppConfig.deeplinkScheme`). Không có universal link.
- Nhận URL: `RootView.onOpenURL` → `LinkOpener.open(url)` (`container.links`): `google.handle(url)` trả `true` (callback đăng nhập Google) → dừng; ngược lại parse → `router.open`.
- Thử tay (app đã cài, simulator đang chạy). **Simulator hiện hộp thoại "Open in “PokePoke Dev”?" → bấm Open.** Hoặc dùng Deeplink tester của con bọ (debugtool.md):

```sh
xcrun simctl openurl booted "pokepoke-dev://pokemon/25"
xcrun simctl openurl booted "pokepoke-dev://quiz"
xcrun simctl openurl booted "pokepoke-dev://chat"
xcrun simctl openurl booted "pokepoke-dev://store"
xcrun simctl openurl booted "pokepoke-dev://store/subscription"
xcrun simctl openurl booted "pokepoke-dev://favourite"
xcrun simctl openurl booted "pokepoke-dev://me/sessions"
xcrun simctl openurl booted "pokepoke-dev://me/credit"
xcrun simctl openurl booted "pokepoke-dev://unknown"      # không làm gì
# QA: pokepoke-qa://..., Prod: pokepoke://...
```

## 3. Notification (giả lập push)

Không có push thật (cần tài khoản Apple trả phí). App chỉ: (1) xin quyền hiển thị một lần, (2) hiện banner cả khi đang mở, (3) bấm → mở Details qua đường deeplink.

- **Xin quyền** (I13, AppShell): `RootView` `.task(id: container.settings.onboardingCompleted)`: đã xong onboarding và `!settings.notificationPermissionAsked` → `NotificationPermission.request()` (protocol trong AppShell bọc `UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])`, fake trong test) → `settings.notificationPermissionAsked = true` dù đồng ý hay từ chối. Không giải thích trước, không hỏi lại.
- **Bấm notification**: `AppDelegate` (contracts.md §10.1) lọc `userInfo` thành `[String: String]` → `container.links.openNotification(fields)` → `RandomPokemonPush.pokemonId` (type phải `random_pokemon`, id nguyên dương; sai → bỏ qua) → `open("<scheme>://pokemon/<id>")` → bảng §2 (chưa đăng nhập → Login trước).
- `UNUserNotificationCenter.current().delegate = self` đặt trong `application(_:didFinishLaunchingWithOptions:)` để bấm notification khi app đã tắt vẫn tới được.
- Payload: `scripts/push/random-pokemon-dev.apns` (và `-qa`, `-prod` đổi `Simulator Target Bundle` + URL ảnh). Field ngoài `aps` giống `data` của backend (api.md §10.3). Text `aps.alert` cố định tiếng Anh:

```json
{
  "Simulator Target Bundle": "com.khangtm.pokepoke.dev",
  "aps": { "alert": { "title": "Pokémon of the moment", "body": "Meet Pikachu! Tap to see its details." }, "sound": "default" },
  "type": "random_pokemon",
  "pokemonId": "25",
  "pokemonName": "pikachu",
  "imageUrl": "https://dev.pokepoke-khang.duckdns.org/images/thumb/25.png",
  "slotAt": "2026-12-15T00:00:00Z"
}
```

```sh
xcrun simctl push booted com.khangtm.pokepoke.dev scripts/push/random-pokemon-dev.apns
```

**Phải cấp quyền notification trong app trước**, nếu không lệnh báo `UNErrorDomain code=2003 ... Source is not authorized` (đã gặp). Cách khác: nút "Notification" trong con bọ (tự xin quyền). Payload sai (`"type": "other"`) → bấm chỉ mở app.

## 4. iPad (split view)

- `AdaptiveSplit` (`DesignSystem/Components/AdaptiveSplit.swift`) dùng **cùng một path** cho iPhone và iPad: iPhone = `NavigationStack(path:)`; iPad = `NavigationSplitView`, cột phải hiển thị `path[0]` và push `path[1...]`. Xoay máy / Split View đa nhiệm đổi size class giữa chừng vẫn giữ màn đang xem.
- Cột phải khi chưa chọn: `ContentUnavailableView(home_select_pokemon)`. Cột trái rộng 340–520pt (đủ 2 cột card).
- Chọn Pokémon khác ở cột trái → `router.show` thay path → cột phải dựng lại (`.id(first)`).
- **Đã chạy thử** trên `iPad Pro 11-inch (M5)`: lưới bên trái tải dữ liệu thật, cột phải hiện placeholder, tiếng Việt khi chạy với `-AppleLanguages (vi)`.

## 5. `AppShell/RootView.swift` (đã chạy thử)

> **I31a:** `RootView.swift` còn ở gốc `AppShell`; `AdaptiveSplit` ở `DesignSystem/Components/` (I31d).
>
> **I31f** (thay khối code bên dưới khi khác): không còn wrapper `XxxScreen` / thư mục `Screens/`: `destination` dựng thẳng View của feature, View giữ ViewModel bằng `@State`. RootView gọi `container.lifecycle` (khởi động, lên / xuống nền, heartbeat, ghi màn, quyền notification) và `container.links` (`LinkOpener`: URL, notification).

Bản nháp: tab Favourite / Me và các `destination` còn là `Text(verbatim:)` giữ chỗ — task tương ứng thay bằng view thật (ghi chú `// Ixx:` trong code).

```swift
import DesignSystem
import FeatureAuth
import FeatureHome
import FeatureOnboarding
import Localization
import Navigation
import SwiftUI

public struct RootView: View {
    private let container: AppContainer

    public init(container: AppContainer) { self.container = container }

    public var body: some View {
        @Bindable var router = container.router
        TabView(selection: $router.selectedTab) {
            Tab(L10n.string("home_tab"), systemImage: "house", value: AppTab.home) {
                AdaptiveSplit(path: $router.homePath, placeholderKey: "home_select_pokemon") {
                    HomeView(viewModel: container.home)
                } destination: { route in
                    destination(route)
                }
            }
            .accessibilityIdentifier("tab_home")
            Tab(L10n.string("favourite_tab"), systemImage: "heart", value: AppTab.favourite) {
                AdaptiveSplit(path: $router.favouritePath, placeholderKey: "home_select_pokemon") {
                    Text(verbatim: "favourite").accessibilityIdentifier("tab_root_favourite")   // I08: FavouriteView
                } destination: { route in
                    destination(route)
                }
            }
            .accessibilityIdentifier("tab_favourite")
            Tab(L10n.string("profile_tab"), systemImage: "person", value: AppTab.me) {
                NavigationStack(path: $router.mePath) {
                    Text(verbatim: "me").accessibilityIdentifier("tab_root_me")                  // I11a: ProfileView
                        .navigationDestination(for: Route.self) { destination($0) }
                }
            }
            .accessibilityIdentifier("tab_me")
        }
        .tabViewStyle(.sidebarAdaptable)
        .fullScreenCover(isPresented: Binding(get: { !container.settings.onboardingCompleted }, set: { _ in })) {
            OnboardingView(viewModel: container.makeOnboardingViewModel())
        }
        .sheet(isPresented: $router.isLoginPresented, onDismiss: { router.loginDismissed() }) {
            LoginView(viewModel: container.makeLoginViewModel())
        }
        .onOpenURL { container.open($0) }
        .task { await container.start() }
    }

    @ViewBuilder private func destination(_ route: Route) -> some View {
        switch route {
        case .details(let id): Text(verbatim: "details \(id)").accessibilityIdentifier("details_\(id)")   // I07: DetailsView
        case .sessions: Text(verbatim: "sessions")                                                          // I11a: SessionsView
        }
    }
}

/// iPhone (compact): một NavigationStack. iPad (regular): NavigationSplitView — cột trái là `root`,
/// cột phải là `path[0]` (vd. Details) và các route sau đó push trong cột phải.
/// Cùng một `path` cho cả hai kiểu → xoay máy / đổi kích thước cửa sổ iPad không mất vị trí.
struct AdaptiveSplit<Root: View, Destination: View>: View {
    @Binding var path: [Route]
    let placeholderKey: String
    @ViewBuilder let root: () -> Root
    @ViewBuilder let destination: (Route) -> Destination
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        if sizeClass == .regular {
            NavigationSplitView {
                root().navigationSplitViewColumnWidth(min: 340, ideal: 420, max: 520)   // đủ 2 cột card
            } detail: {
                if let first = path.first {
                    NavigationStack(path: Binding(get: { Array(path.dropFirst()) }, set: { path = [first] + $0 })) {
                        destination(first).navigationDestination(for: Route.self) { destination($0) }
                    }
                    .id(first)                       // chọn Pokémon khác → stack mới
                } else {
                    ContentUnavailableView(L10n.string(placeholderKey), systemImage: "circle.circle")
                }
            }
        } else {
            NavigationStack(path: $path) {
                root().navigationDestination(for: Route.self) { destination($0) }
            }
        }
    }
}
```

## 6. Bẫy đã gặp / dễ sai

| Sai | Đúng |
|---|---|
| `$router.paths[.home, default: []]` (dictionary) | Lỗi compile "subscript index of type '() -> [Route]' in a key path must be Hashable" → mỗi tab một thuộc tính `homePath`... |
| ViewModel tự sửa `router.homePath.append(...)` | Gọi `router.show` / `push` để luật đăng nhập luôn chạy |
| Mở Login bằng `.fullScreenCover` | `.sheet` (chuẩn iOS); đóng bằng vuốt cũng phải gọi `loginDismissed()` → dùng `onDismiss:` |
| Hai `.onOpenURL` (App và RootView) | Chỉ một ở RootView; Google xử lý trong `LinkOpener.open` qua `GoogleSignInProviding.handle` |
| `GIDSignIn.signIn(withPresenting: root)` khi sheet Login đang mở | Trình bày từ view controller trên cùng (`presentedViewController` cuối) — đã có trong `GoogleSignInTokenSource` |
| Kiểm tab bằng text giữ chỗ trong UI test | `app.navigationBars["Home"]` (tiêu đề màn) |

## 7. UI test liên quan

| Test (XCUITest, `UITests/`) | Task |
|---|---|
| Lần đầu (`-uitest-reset`) thấy onboarding; Skip → `navigationBars["Home"]`; mở lại (không reset) → không thấy onboarding | I06 (đã có, đã chạy thử) |
| Backend giả (`-uitest-stub-network`): Next qua 3 trang onboarding → lưới; cuộn tải trang 2; tìm "pikahcu" → Pikachu, xóa chữ → list; không kết quả → `home_search_not_found`; bấm card chưa đăng nhập → sheet Login, `auth_close` đóng; tiếng Việt → `navigationBars["Trang chủ"]` (contracts.md §10.4) | I06a |
| Đổi tab Favourite → thấy nút đăng nhập (`favourite_login`) | I08 |
| Tab Me chưa đăng nhập → thấy `profile_login`; hàng ngôn ngữ hiện "English" | I11a |
| `XCUIDevice.shared.system.open(URL(string: "pokepoke-dev://pokemon/25")!)` khi đã qua onboarding, chưa đăng nhập → thấy `auth_google`; bấm `auth_close` → sheet đóng, vẫn tab Home | I12 (hộp thoại "Open in" chặn → bấm "Open" trong `XCUIApplication(bundleIdentifier: "com.apple.springboard")`) |
| Con bọ (debugtool.md §5) | I15 |
