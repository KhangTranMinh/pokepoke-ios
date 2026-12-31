# Poke Poke iOS

App iOS (SwiftUI, SwiftData, theo cách làm chuẩn của iOS) của Poke Poke, cùng tính năng với app Android ([`pokepoke-android`](https://github.com/KhangTranMinh/pokepoke-android)), gọi cùng backend ([`pokepoke-backend`](https://github.com/KhangTranMinh/pokepoke-backend)).

**Chỉ chạy trên iOS Simulator** (không có tài khoản Apple Developer trả phí): không push thật, không universal link, không phát hành. Chi tiết: [docs/requirements.md](docs/requirements.md).

## Bắt đầu

Cần Xcode 27+ (iOS 27 simulator) và `brew install xcodegen`. Chỉ simulator trên Mac Apple silicon (`arm64`): framework CMP `Packages/PokePokeKit/Frameworks/` (cách cập nhật: [README](Packages/PokePokeKit/Frameworks/README.md)) không có slice `x86_64`. Trang Flutter ở `Packages/PokePokeCollection/` (cùng README đó), build app không cần cài Flutter.

```sh
make generate      # sinh PokePoke.xcodeproj từ project.yml (không commit file này)
open PokePoke.xcodeproj   # chọn scheme PokePoke-Dev / PokePoke-QA / PokePoke-Prod, bấm Run (simulator)
```

Hoặc build + cài + chạy bản Dev từ dòng lệnh:

```sh
xcodebuild -derivedDataPath build/DerivedData -project PokePoke.xcodeproj -scheme PokePoke-Dev \
  -configuration "Dev Debug" -destination 'platform=iOS Simulator,name=iPhone 18 Pro' EXCLUDED_ARCHS=x86_64 build
xcrun simctl boot "iPhone 18 Pro"; open -a Simulator
xcrun simctl install booted "build/DerivedData/Build/Products/Dev Debug-iphonesimulator/PokePoke.app"
xcrun simctl launch booted com.khangtm.pokepoke.dev
```

### Test

| Lệnh | Làm gì |
|---|---|
| `make test-unit` | Test của Swift Package `PokePokeKit` (Swift Testing, không gọi mạng) |
| `make test-ui` | `PokePokeTests` (code trong App target, vd. debug tool) + UI test (XCUITest, backend giả `-uitest-stub-network`, không gọi mạng thật) |
| `make format` | Định dạng code bằng `swift-format` (cấu hình `.swift-format`) |
| `make lint` | `swift-format lint --strict`; `make check` chạy lint đầu tiên |
| `make check-fast` | Lint + toàn bộ test, chỉ bản Dev; dùng cho từng task |
| `make check` | Lint + build 3 cấu hình + kiểm Prod không có debug tool + toàn bộ test; xong in `make check: OK` |

Simulator mặc định là iPhone đầu tiên có sẵn; đổi bằng `make check SIM="iPhone 18 Pro"`. Chỉ chạy **một** `xcodebuild` mỗi lần (chạy song song → `database is locked`); simulator báo "Busy" → `xcrun simctl shutdown all` rồi chạy lại.

### 3 cấu hình

| | Dev | QA | Prod |
|---|---|---|---|
| Scheme / configuration | `PokePoke-Dev` / `Dev Debug`, `Dev Release` | `PokePoke-QA` / `QA Debug`, `QA Release` | `PokePoke-Prod` / `Prod Debug`, `Prod Release` |
| Bundle ID | `com.khangtm.pokepoke.dev` | `com.khangtm.pokepoke.qa` | `com.khangtm.pokepoke` |
| Tên app | PokePoke Dev | PokePoke QA | PokePoke |
| Backend | `dev.pokepoke-khang.duckdns.org` | `qa.pokepoke-khang.duckdns.org` | `pokepoke-khang.duckdns.org` |
| Deeplink scheme | `pokepoke-dev://` | `pokepoke-qa://` | `pokepoke://` |
| Debug tool (con bọ) | có | có | **không** |

Giá trị theo cấu hình chỉ nằm ở `configs/*.xcconfig` (→ `Info.plist` → `AppConfig`). Cài cả 3 cùng lúc trên một simulator được (bundle ID khác nhau).

## App icon

Icon dạng Icon Composer nhiều lớp (`App/AppIcon{,-Dev,-QA}.icon`: Light / Dark / Clear / Tinted do hệ thống dựng). Sinh lại toàn bộ lớp + `icon.json` (chỉnh hình học / màu trong script):

```sh
xcrun swift scripts/make-icons.swift
```

## Đổi ngôn ngữ

App theo ngôn ngữ iOS chọn cho app, không có bộ đổi trong app: Settings → PokePoke (Dev / QA) → Language → English / Tiếng Việt (iOS tự khởi động lại app). Tab Me hiện ngôn ngữ đang dùng + nút mở Settings. Lưu ý: Settings chỉ hiện mục Language khi máy có từ 2 ngôn ngữ trở lên trong Settings → General → Language & Region. Thử nhanh: chạy với launch argument `-AppleLanguages (vi)`.

## Debug tool (con bọ)

Chỉ ở **Dev và QA** (Prod không biên dịch code này, `make check` kiểm bằng `debugtool symbols: ... Prod Debug=0, Prod Release=0`). Nút tròn đỏ hình con bọ nổi trên mọi màn: kéo để đổi chỗ (bám mép trái / phải), nhấn giữ 0,8 giây để ẩn tới lần mở app sau, bấm để mở menu: thông tin app, network log, storage (UserDefaults / Keychain / file), deeplink tester, notification tester. Chi tiết: [docs/debugtool.md](docs/debugtool.md).

## Thử deeplink

App đã cài trên simulator đang chạy. Scheme theo cấu hình: Dev `pokepoke-dev://`, QA `pokepoke-qa://`, Prod `pokepoke://`.

```sh
xcrun simctl openurl booted "pokepoke-dev://pokemon/25"
xcrun simctl openurl booted "pokepoke-dev://favourite"
xcrun simctl openurl booted "pokepoke-dev://me/sessions"
xcrun simctl openurl booted "pokepoke-qa://home"      # QA
xcrun simctl openurl booted "pokepoke://me"           # Prod
```

**Simulator hiện hộp thoại "Open in “PokePoke Dev”?" → bấm Open.** Cũng thử được bằng Deeplink tester của con bọ (Dev / QA), không cần dòng lệnh.

| Path | Đích | Cần đăng nhập |
|---|---|---|
| (rỗng), `home` | tab Home | không |
| `favourite` | tab Favourite | không |
| `me` | tab Me | không |
| `me/sessions` | tab Me → Sessions | có |
| `pokemon/{id}` (id nguyên dương) | tab Home → Details | có |
| khác (id sai, scheme của bản khác) | bỏ qua | — |

Không phân biệt hoa thường, bỏ `/` cuối và query. Chưa đăng nhập: hiện sheet Login, đăng nhập xong mới mở đích (đóng sheet thì bỏ). Chưa xong onboarding: link được giữ, mở sau khi xong. Chi tiết: [docs/navigation.md](docs/navigation.md) §2.

## Thử notification

Không có push thật; dùng `simctl push` với payload giả (app đã cài trên simulator đang chạy).

1. Mở app, xong onboarding → hộp thoại xin quyền notification hiện **một lần** → bấm Allow. (Chưa cấp quyền thì `simctl push` báo `UNErrorDomain code=2003 ... Source is not authorized`.)
2. Đẩy payload theo cấu hình:

```sh
xcrun simctl push booted com.khangtm.pokepoke.dev scripts/push/random-pokemon-dev.apns
xcrun simctl push booted com.khangtm.pokepoke.qa  scripts/push/random-pokemon-qa.apns     # QA
xcrun simctl push booted com.khangtm.pokepoke     scripts/push/random-pokemon-prod.apns   # Prod
```

3. Banner hiện cả khi app đang mở. Bấm banner → Details #25. Chưa đăng nhập → sheet Login hiện trước, đăng nhập xong mới mở Details. `type` khác `random_pokemon` (hoặc `pokemonId` sai) → bấm chỉ mở app.

Cũng thử được bằng Notification tester của con bọ (Dev / QA): hẹn notification local sau 3 giây với cùng payload, tự xin quyền nếu chưa hỏi. Chi tiết: [docs/navigation.md](docs/navigation.md) §3.

## Tài liệu

- **[Tích hợp backend và trang cross-platform](docs/integration.md)**: đọc khi gọi API mới hoặc cập nhật trang nhúng
- [Yêu cầu](docs/requirements.md) · [Kế hoạch kỹ thuật](docs/plan.md) · [Khung project](docs/scaffold.md) · [Contracts](docs/contracts.md) · [Điều hướng](docs/navigation.md) · [Màn hình](docs/screens.md) · [Debug tool](docs/debugtool.md) · [Đo tốc độ](docs/performance.md) · [Task](docs/tasks.md) · [Quyết định](docs/decisions.md)
- Hợp đồng API: docs của repo `pokepoke-backend` (nguồn chuẩn).
- Quy ước làm việc với git / agent: [CLAUDE.md](CLAUDE.md).
