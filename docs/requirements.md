# Poke Poke iOS — Yêu cầu

## 1. Tổng quan

App iOS hiển thị thông tin Pokémon, **cùng tính năng và hành vi** với app Android (`../pokepoke-android/docs/requirements.md`), dữ liệu từ backend `pokepoke-backend` (hợp đồng: `../pokepoke-backend/docs/api.md`). Viết bằng **SwiftUI**.

**Ràng buộc: chỉ chạy trên iOS Simulator**, không có tài khoản Apple Developer trả phí (chỉ cần Xcode trên Mac, không cần Apple ID để chạy simulator).

## 2. Tính năng và khả năng chạy trên simulator

| Tính năng (giống Android) | Simulator, không tài khoản trả phí | Ghi chú |
|---|---|---|
| Onboarding lần đầu | ✅ | |
| Đăng nhập Google → session backend | ✅ | GoogleSignIn-iOS; cần iOS OAuth client (bundle ID) trong Google Cloud, miễn phí. `serverClientID` = Web client ID nên ID token có `aud` = Web client ID, backend không đổi (api.md §8) |
| Tab Home: danh sách phân trang 20, tìm kiếm gần đúng | ✅ | |
| Details: thông tin, ảnh, kỹ năng, chỉ số, tiến hóa, nút favourite | ✅ | |
| Tab Favourite: đồng bộ server + cache offline | ✅ | |
| Tab Me: tài khoản, danh sách phiên + đăng xuất từ xa, phiên bản, đăng xuất, đổi ngôn ngữ en / vi không restart | ✅ | |
| Quy tắc đăng nhập (Home không bắt buộc; Details / phiên cần đăng nhập; Favourite / Me hiện nút đăng nhập) | ✅ | |
| Deeplink custom scheme (`pokepoke-dev://pokemon/25`...) | ✅ | Mở bằng `xcrun simctl openurl booted <uri>` |
| Link https (universal link) | ❌ | Cần Associated Domains → tài khoản trả phí. Android cũng chưa verify được |
| Push Pokémon ngẫu nhiên thật (FCM) | ❌ | FCM trên iOS cần APNs key → tài khoản trả phí. **Thay bằng**: hiển thị + bấm notification từ payload giả (`xcrun simctl push`), mở đúng Details |
| Heartbeat gửi backend (api.md §11) | ✅ | `platform` = `ios` |
| Crash reporting (Crashlytics) | ⏸ | Để sau |
| Cài máy thật / phát hành (TestFlight, App Distribution) | ❌ | Apple ID miễn phí cài máy thật được nhưng hết hạn 7 ngày; ngoài phạm vi |

## 3. Môi trường

Ba cấu hình build (không có `stg`: stg của Android chỉ khác flavor phát hành, iOS không phát hành):

| Cấu hình | Bundle ID | Backend | Deeplink scheme | Firebase / Google Cloud project |
|---|---|---|---|---|
| Dev | `com.khangtm.pokepoke.dev` | `https://pokepoke-dev.duckdns.org/` | `pokepoke-dev` | `pokepoke2026` |
| QA | `com.khangtm.pokepoke.qa` | `https://pokepoke-qa.duckdns.org/` | `pokepoke-qa` | `pokepoke2026` |
| Prod | `com.khangtm.pokepoke` | `https://pokepoke-prod.duckdns.org/` | `pokepoke` | `pokepoke2026-prod` |

Cả ba cài song song được trên cùng simulator.

## 4. Yêu cầu kỹ thuật

- SwiftUI, multi-module (Swift Package), kiến trúc như Android (`docs/plan.md`).
- Test cho mọi module (Swift Testing); test UI chính bằng XCUITest.
- Đa ngôn ngữ en (mặc định) + vi, theo ngôn ngữ máy, đổi trong app không restart; không hardcode chuỗi.
- Hỗ trợ iPhone và iPad (bố cục thích ứng, tương ứng hỗ trợ foldable bên Android).
