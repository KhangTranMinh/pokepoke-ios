# Phase 3: quiz, credit, chatbot, kho quà, thanh toán, tin in-app

> Hợp đồng API: `../pokepoke-backend/docs/api.md` §13–§22 (**nguồn chuẩn**, file này không chép lại JSON). Kế hoạch chung: `../pokepoke-backend/docs/plan.md` §13. File này là đặc tả phía iOS, ngang hàng `contracts.md` cho phần mới. Kiến trúc, lỗi, test vẫn theo plan.md §3.
>
> **iOS chạy song song với backend và Android, theo từng task:** mỗi task bắt đầu được khi task backend ghi trong ngoặc đã review xong, test bằng stub và JSON mẫu của api.md (không làm lớp mock, không cần task ghép); kiểm với API thật ở task cuối mỗi đợt. Không chờ Android xong cả đợt. Đọc lại api.md đầu mỗi task vì hợp đồng có thể đã chỉnh.

## 1. Phần mới theo target

| Target | Thêm |
|---|---|
| `FlagDomain` | `AppFeature` (enum theo key của api.md §13.1) |
| `Networking`, `ServerRules` | Header `X-Installation-Id`, `X-Session-Id` trong `ClientHeaders`; `403 feature_disabled` → callback `onFeatureDisabled(key)` (như `onUpdateRequired`); đọc `X-InApp-Pending`; `HTTPRequest.isAnonymous` để gửi không Bearer |
| `<X>Domain` | Model + protocol repository + store (`State/`) cho từng phần |
| `<X>Data` | Cài đặt repository, bản lưu, hàng chờ sự kiện (SwiftData) |
| Feature mới sau I31e | subscription → `FeaturePayment`; giao diện (avatar, khung, hệ) → `FeatureAppearance`; tin in-app → `FeatureInAppMessage` (`SubscriptionStore`, `AppearanceStore`, `InAppMessageStore` ở `<X>Domain/State`) |
| `Navigation` | `AppTab.explore` (Home · Explore · Favourite · Me), `Router.explorePath`; `Route`: `credit`, `quiz`, `chatbot`, `rewards`, `collection`, `subscription`, `transactions`, `appearance`; `Route.features: [AppFeature]`; deeplink api.md §22 |
| Target mới | `FeatureCredit`, `FeatureExplore`, `FeatureQuiz`, `FeatureChatbot`, `FeaturePayment`, `FeatureAppearance` (phụ thuộc như các Feature khác) |
| App target | `CrossPlatform/`: nối trang nhúng vào `RootView`. Framework CMP và cầu nối ở product riêng `RewardsHost` của package (I25; thư mục `Sources/Embedded/`) |

`installationId` dùng lại giá trị của heartbeat, không sinh mới.

## 2. Đợt 0: nền

- **`FeatureFlagsStore`** (`@MainActor @Observable`): `isEnabled(_:)`, `refresh()`; vẽ từ bản lưu trong `KeyValueStore`, chưa có thì tắt hết. Làm mới theo api.md §13.3. Bị `403` → tắt cờ đó, tải lại.
- **`Router`**: route có cờ tắt → về Home và hiện alert `featureflag_paused`; đang ở trong màn mà cờ tắt thì cũng vậy. Vừa đăng nhập thì chờ lần tải cờ đang chạy, tối đa 3 giây, rồi mới xét.
- **`CreditStore`**: `balance`, `isStale`, `refresh()`, `ticket()` + `update(balance:ticket:)`; xóa khi đăng xuất.
- **Tab Me**: section mới, mỗi hàng ẩn khi cờ tắt: Credit · Nạp credit và gói · Avatar và giao diện. **Chưa đăng nhập: không thấy section này.** Hàng chưa có màn thì chưa thêm.
- **`EventTracker`**: phiên, `seq`, hàng chờ 500, gửi theo api.md §15.5. `screen_viewed` ghi ở `RootView` khi route trên cùng của tab đang chọn đổi, không rải trong từng màn. Trên iPad tính theo cột Details. Công tắc "Chia sẻ dữ liệu sử dụng" ở tab Me, mặc định bật.
- **`PrivacyInfo.xcprivacy`**: thêm `NSPrivacyCollectedDataTypeProductInteraction` và `NSPrivacyCollectedDataTypeDeviceID` (liên kết user: có; tracking: không; mục đích: Analytics, AppFunctionality).
- **Debug tool**: xem cờ, ép bật / tắt (Dev, QA).

## 3. Explore, quiz, chatbot

- **Tab Explore**: mỗi tính năng (quiz, kho quà, bộ sưu tập) một thẻ giới thiệu; **xem được khi chưa đăng nhập**, không gọi API ngoài cờ. Bấm thẻ → `router.push(route)`: route `requiresLogin` nên Router tự hiện sheet Login, đăng nhập xong mở thẳng màn đó, đóng sheet thì ở lại Explore. Cờ tắt thì ẩn thẻ; mọi thẻ tắt thì ẩn tab, đang đứng ở đó thì về Home.
- **Điều hướng**: màn từ Explore và Me push trong `NavigationStack` của tab, ẩn thanh tab (`.toolbarVisibility(.hidden, for: .tabBar)`); riêng Sessions giữ như hiện nay. Mở nạp credit từ quiz / chatbot cũng là push nên Back về đúng chỗ. Kho quà và bộ sưu tập: §4.
- **Deeplink**: `quiz`, `rewards`, `collection` → tab Explore + route; `me/credit`, `me/subscription` → tab Me + route; `chatbot` → tab Home + route.

- **Quiz**: `Phase`: `loading`, `playing`, `submitting(optionId)`, `result`, `dailyLimit(resetsAt)`, `noQuiz`, `failed`. Thử lại sau lỗi mạng gửi cùng `optionId`. VoiceOver đọc "Bóng đen của một Pokémon".
- **Nút nổi chatbot**: đặt ở màn gốc của từng tab (`safeAreaInset`, iPad split view dùng `overlay`), góc dưới phải, hiện khi tab đang ở gốc, cờ bật, bàn phím đóng. Danh sách nhờ vậy không bị che.
- **Bubble**: enum `ChatbotBubble` có `case unknown(fallback: String)`; DTO giải mã theo `type`, loại lạ hoặc thiếu field → `unknown`.
- `messageId` sinh khi bấm gửi, giữ nguyên khi thử lại. Hội thoại không lưu. Hiệu ứng gõ tắt khi `accessibilityReduceMotion` hoặc trong UI test.

## 4. Kho quà (CMP), bộ sưu tập (Flutter)

- Hợp đồng `HostApi`: `../pokepoke-backend/docs/ideas-261225/crossplatform-tasks.md` (chuyển sang repo `pokepoke-crossplatform` khi có).
- Target `RewardsHost` (I25) chứa cầu nối và `RewardsPageViewController`; I29 thêm callback nạp credit / số dư / `screen_viewed`. Phần giữ trang (`EmbeddedPage*`, `RewardsPageActions`) ở `Embedded/Shared`, `CollectionHost` dùng lại. `AppShell` không link framework: App target đưa hàm dựng trang (`App/CrossPlatform/RewardsHosting.swift`) vào `RootView`.
- Cầu nối gọi qua `HTTPClient` nên có đủ Bearer, refresh, header. `suspend` của Kotlin thành `async` ở Swift: hủy `Task` phải hủy request.
- Kho quà (I29): **push** toàn màn hình trong stack của tab Explore, không `fullScreenCover` (màn nạp phải đè lên được rồi Back về trang, và sheet thanh toán nằm ở `RootView`). Đóng thì về Explore. Mất phiên → đóng trang, mở sheet Login. Chi tiết: screens.md §12.

## 5. Thanh toán và gói

- Mở `checkoutUrl` bằng `SFSafariViewController` trong `.sheet`. **Không** `WKWebView`, không `ASWebAuthenticationSession`.
- **Trang thanh toán không biết gì về app** và không gọi lại app. App biết kết quả bằng `GET v1/payments/orders/{id}`:
  - mỗi 3 giây khi trang đang mở; `succeeded`, `canceled`, `expired` → app tự đóng trang;
  - khi trang đóng: dùng `.sheet(onDismiss:)`, bắt được cả bấm Done lẫn vuốt xuống (`safariViewControllerDidFinish` chỉ chắc chắn cho nút Done). Đóng trang không cho biết kết quả;
  - khi mở lại app mà còn `payment.id` đang chờ (lưu trong `KeyValueStore`).
- Vẫn `pending` sau khi đóng: hiện "Chưa thanh toán xong" với nút Tiếp tục (mở lại link) và Kiểm tra lại.
- Thanh toán đang chờ nằm ở `PaymentStore` (`PaymentDomain`), sheet thanh toán đặt ở `RootView`.
- Quyền lợi vẽ từ `benefits` của `GET v1/payments/products`; trên iOS dòng đổi icon có hiệu lực.

## 6. Avatar, khung, giao diện, icon

- `AppearanceStore` vẽ theo `effective`, lưu bản gần nhất. Bộ màu theo hệ trong `DesignSystem`, đưa xuống qua `Environment`; test tương phản ≥ 4,5:1. Giá trị màu lấy giống Android.
- **Đổi icon**: `UIApplication.setAlternateIconName`. Icon phụ khai báo trong `project.yml` / asset catalog cho cả Dev, QA, Prod; Dev và QA giữ dải nhãn (cách vẽ như I19). iOS hiện thông báo mỗi lần đổi, nên chỉ gọi khi tên khác icon hiện tại.
- Hết gói: lần mở app sau, `effective.iconId` là `null` → về icon mặc định.

## 7. Tin in-app

- `InAppMessageStore`: tải khi vào foreground và khi thấy `X-InApp-Pending: 1` (gộp 1 lần / 10 giây). Tối đa 1 tin mỗi lần mở app; không hiện ở Onboarding, Login, quiz, kho quà, thanh toán.
- `shown` / `clicked` / `dismissed` gửi **kể cả khi tắt theo dõi**; id đã hiện và hành động chưa gửi được lưu lại, gửi bù.
- Không có push thật (không có tài khoản Apple Developer): bỏ qua api.md §21.4. Tab Me có công tắc nhận tin khuyến khích.
