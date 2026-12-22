# Poke Poke iOS

App iOS (SwiftUI, SwiftData, theo cách làm chuẩn của iOS) của Poke Poke, cùng tính năng với app Android ([`pokepoke-android`](https://github.com/KhangTranMinh/pokepoke-android)), gọi cùng backend ([`pokepoke-backend`](https://github.com/KhangTranMinh/pokepoke-backend)).

**Chỉ chạy trên iOS Simulator** (không có tài khoản Apple Developer trả phí): không push thật, không universal link, không phát hành. Chi tiết: [docs/requirements.md](docs/requirements.md).

## Bắt đầu

Cần Xcode 27+ và `brew install xcodegen`.

```sh
make generate      # sinh PokePoke.xcodeproj từ project.yml (không commit file này)
open PokePoke.xcodeproj   # chọn scheme PokePoke-Dev / PokePoke-QA / PokePoke-Prod
make check         # build 3 cấu hình + test package + UI test
```

(Lệnh trên có sau task I01.)

## Thử deeplink

App đã cài trên simulator đang chạy. Scheme theo cấu hình: Dev `pokepoke-dev://`, QA `pokepoke-qa://`, Prod `pokepoke://`.

```sh
xcrun simctl openurl booted "pokepoke-dev://pokemon/25"
xcrun simctl openurl booted "pokepoke-dev://favourite"
xcrun simctl openurl booted "pokepoke-dev://me/sessions"
xcrun simctl openurl booted "pokepoke-qa://home"      # QA
xcrun simctl openurl booted "pokepoke://me"           # Prod
```

**Simulator hiện hộp thoại "Open in “PokePoke Dev”?" → bấm Open.** Cũng thử được bằng Deeplink tester của con bọ (Dev / QA).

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
xcrun simctl push booted com.khangtm.pokepoke.dev Tools/push/random-pokemon-dev.apns
xcrun simctl push booted com.khangtm.pokepoke.qa  Tools/push/random-pokemon-qa.apns     # QA
xcrun simctl push booted com.khangtm.pokepoke     Tools/push/random-pokemon-prod.apns   # Prod
```

3. Banner hiện cả khi app đang mở. Bấm banner → Details #25. Chưa đăng nhập → sheet Login hiện trước, đăng nhập xong mới mở Details. `type` khác `random_pokemon` (hoặc `pokemonId` sai) → bấm chỉ mở app.

Chi tiết: [docs/navigation.md](docs/navigation.md) §3.

## Tài liệu

- [Yêu cầu](docs/requirements.md) · [Kế hoạch kỹ thuật](docs/plan.md) · [Khung project](docs/scaffold.md) · [Contracts](docs/contracts.md) · [Điều hướng](docs/navigation.md) · [Màn hình](docs/screens.md) · [Debug tool](docs/debugtool.md) · [Task](docs/tasks.md) · [Quyết định](docs/decisions.md)
- Hợp đồng API: `../pokepoke-backend/docs/api.md` (nguồn chuẩn).
- Quy ước làm việc với git / agent: [CLAUDE.md](CLAUDE.md).
