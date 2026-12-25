# Poke Poke iOS — Yêu cầu

## 1. Tổng quan

App iOS hiển thị thông tin Pokémon, **cùng tính năng và hành vi** với app Android (`../pokepoke-android/docs/requirements.md`), dữ liệu từ backend `pokepoke-backend` (hợp đồng: `../pokepoke-backend/docs/api.md`). Viết bằng **SwiftUI**.

**Ràng buộc: chỉ chạy trên iOS Simulator**, không có tài khoản Apple Developer trả phí (chỉ cần Xcode trên Mac, không cần Apple ID để chạy simulator).

## 2. Tính năng và khả năng chạy trên simulator

| Tính năng (giống Android) | Simulator, không tài khoản trả phí | Ghi chú |
|---|---|---|
| Onboarding lần đầu | ✅ | |
| Đăng nhập Google → session backend | ✅ | GoogleSignIn-iOS 10.1.0; cần iOS OAuth client (bundle ID) trong Google Cloud, miễn phí (task I10). `serverClientID` = Web client ID nên ID token có `aud` = Web client ID, backend không đổi (api.md §8) |
| Tab Home: danh sách phân trang 20, tìm kiếm gần đúng | ✅ | |
| Details: thông tin, ảnh, kỹ năng, chỉ số, tiến hóa, nút favourite | ✅ | |
| Tab Favourite: đồng bộ server + cache offline (SwiftData) | ✅ | Vuốt để xoá |
| Tab Me: tài khoản, danh sách phiên + đăng xuất từ xa, phiên bản, đăng xuất, ngôn ngữ en / vi | ✅ | Đổi ngôn ngữ ở Settings của iOS (Settings → PokePoke → Language), không đổi trong app |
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
| Dev | `com.khangtm.pokepoke.dev` | `https://dev.pokepoke-khang.duckdns.org/` | `pokepoke-dev` | `pokepoke2026` |
| QA | `com.khangtm.pokepoke.qa` | `https://qa.pokepoke-khang.duckdns.org/` | `pokepoke-qa` | `pokepoke2026` |
| Prod | `com.khangtm.pokepoke` | `https://pokepoke-khang.duckdns.org/` | `pokepoke` | `pokepoke2026-prod` |

Cả ba cài song song được trên cùng simulator.

## 4. Yêu cầu kỹ thuật

- SwiftUI, multi-module (một Swift Package nhiều target), layer như Android (`docs/plan.md` §3).
- Test cho mọi target (Swift Testing); luồng chính không cần mạng bằng XCUITest.
- Đa ngôn ngữ en (mặc định) + vi theo ngôn ngữ iOS chọn cho app (đổi ở Settings, iOS tự khởi động lại app); không hardcode chuỗi.
- Hỗ trợ iPhone và iPad: tab bar nổi / sidebar trên iPad, Home và Favourite dạng 2 cột (`NavigationSplitView`: danh sách trái, Details phải), lưới tự đổi số cột, màn dạng form giới hạn bề rộng.
- Light / dark theo hệ thống.

## 5. Tài liệu

| File | Nội dung |
|---|---|
| [plan.md](plan.md) | Công cụ, kiến trúc, target, cấu hình, mạng, lưu trữ, đa ngôn ngữ, test, checklist |
| [scaffold.md](scaffold.md) | File khung (I01) đã chạy thử + lỗi đã gặp |
| [contracts.md](contracts.md) | Code nền đã chạy thử: Core, Localization, DesignSystem, Networking, Domain (model + protocol repository), SharedState (store), AppData (SwiftData), Router, AppContainer |
| [navigation.md](navigation.md) | Router, luật đăng nhập, iPad split view, deeplink, notification, RootView mẫu |
| [screens.md](screens.md) | Từng màn: state, action, logic, layout, test |
| [debugtool.md](debugtool.md) | Debug tool (con bọ) Dev / QA, code đã chạy thử |
| [phase3.md](phase3.md) | Phase 3 (I22–I35): quiz, credit, chatbot, kho quà, thanh toán, tin in-app |
| [tasks.md](tasks.md) | Thứ tự làm các task |
| [decisions.md](decisions.md) | Quyết định |
| [resources/Localizable.xcstrings](resources/Localizable.xcstrings) | Toàn bộ chuỗi en + vi |
