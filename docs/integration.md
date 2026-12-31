# Tích hợp backend và trang cross-platform

> Đọc trang này đầu tiên khi cần gọi API mới hoặc cập nhật trang nhúng. Ở đây chỉ có **phía app iOS**: nối ở đâu, thêm thế nào, kiểm ra sao. Endpoint và JSON theo docs backend; giao diện và hành vi bên trong trang nhúng theo docs cross-platform.

## 1. Backend

### 1.1. Nối ở đâu

| Việc | Chỗ làm | Chi tiết |
|---|---|---|
| Địa chỉ server theo cấu hình | `BASE_URL` trong `configs/{Dev,QA,Prod}.xcconfig` | [scaffold.md](scaffold.md) |
| Header chung mọi request | `ServerRules/ClientHeaders`: ngôn ngữ, tên máy, nền tảng, phiên bản, id bản cài, id phiên sử dụng | plan.md §6 |
| Bearer, refresh token | `Networking/HTTPClient` cùng `AuthRepositoryImpl` | contracts.md §11 |
| Mã lỗi server → `AppError` | `HTTPClient` và `ServerRules/HTTPErrorRules.server` đọc `error.code`; chữ hiển thị là bản dịch của app, không dùng `message` của server | plan.md §6 |
| Cờ tính năng, `403 feature_disabled` | `FeatureFlagsStore` | contracts.md §13 |
| Bản app quá cũ, `426 update_required` | `AppUpdateStore` | contracts.md §12 |
| Nối các việc trên vào store | `AppShell/Container/HTTPClientHandlers` | |

Nhờ các chỗ trên, feature **không tự** gắn header, gắn token, refresh hay xử lý `401` / `403 feature_disabled` / `426`: chỉ cần gọi qua `HTTPClient`.

### 1.2. Thêm một API

1. Đọc endpoint trong docs backend: field nào có thể `null`, các mã lỗi, có cần đăng nhập không, có cờ không.
2. Trong `Features/Feature<X>/`: model và protocol repository ở `Domain/`, DTO ở `Data/Remote/`, cài đặt repository ở `Data/Repository/`; nối vào `AppShell/Container/`. Mẫu gọn để chép: `FeatureQuiz`.
3. DTO đọc dễ dãi: field lạ bỏ qua; giá trị enum lạ có case riêng, không làm hỏng cả response.
4. Thao tác tiêu credit hoặc tiền: sinh mã yêu cầu một lần và **giữ nguyên mã đó khi gửi lại**, để server không trừ hai lần.
5. Màn sau cờ: khai trong `Route.features`; cờ mới thì thêm vào `AppFeature`.
6. Test repository bằng `FakeTransport` với JSON mẫu: một response thành công và từng mã lỗi mà màn hình xử lý riêng.

JSON mẫu hiện chép tay từ docs backend. Backend đã lên kế hoạch xuất OpenAPI và mẫu sinh tự động; khi có thì thay cách chép tay này (I52 trong [tasks.md](tasks.md)).

## 2. Trang cross-platform

Hai trang do repo cross-platform làm, app nhúng dưới dạng framework:

| Trang | Công nghệ | Framework | Màn trong app |
|---|---|---|---|
| Kho quà, giỏ, đổi quà | Compose Multiplatform | `Packages/PokePokeKit/Frameworks/PokePokeRewards.xcframework` | `Route.rewards`, `.rewardsCart` |
| Bộ sưu tập | Flutter | `Packages/PokePokeCollection` | `Route.collection` |

### 2.1. Ai lo gì

| App | Trang |
|---|---|
| Token, header, refresh, `401`, `403 feature_disabled`, `426` | Nội dung, bố cục, trạng thái tải / trống / lỗi |
| Mở, đóng màn; đăng nhập; mở màn nạp credit | Thanh trên, nút đóng, nút nạp credit |
| Đưa vào ngôn ngữ và 12 màu | Vẽ theo ngôn ngữ và màu nhận được |
| Ghi sự kiện `screen_viewed` | Báo tên màn đang hiện |

Trang **không** giữ token và **không** tự gọi API. Nó nhờ app gửi request qua cầu nối. Ảnh thì trang tự tải theo URL.

### 2.2. Nối ở đâu

Hành vi từng trang: screens.md §12 (kho quà), §15 (bộ sưu tập), §13 (màu).

| Phần | Việc |
|---|---|
| `Embedded/RewardsHost/RewardsBridge` | Cài đặt `IosHostApi` qua `HTTPClient`; chỉ nhận đúng các cặp method + đường dẫn trong danh sách; `completion` được gọi đúng một lần mỗi request |
| `Embedded/CollectionHost/CollectionBridge` | Cài đặt `CollectionHostApi`; chỉ một lời gọi |
| `Embedded/Shared` | Khung giữ trang, các hành động trang nhờ app làm, `EmbeddedPalette` (12 màu cho cả hai trang) |
| `AppShell/CrossPlatform` | Callback của trang nối vào store và `Router` |
| `App/CrossPlatform` | Hàm dựng trang; chỉ App target link hai framework, `AppShell` thì không |
| `App/CrossPlatform/PageBadge.swift` | Bật nhãn công nghệ cho người test ở Dev, QA; Prod tắt |

Ba điều dễ sai:

- Đóng trang kho quà thì **luôn tải lại số dư**: đơn đổi quà có thể đã trừ credit mà trang chưa kịp báo.
- Body và response đi qua cầu nối phải **giữ nguyên**, kể cả field phụ trong `error`.
- Trang kho quà nhận màu **một lần** lúc tạo, đổi giao diện thì phải dựng lại trang; bộ sưu tập đổi màu được khi đang mở.

### 2.3. Cập nhật framework

1. Build và chép theo [Packages/PokePokeKit/Frameworks/README.md](../Packages/PokePokeKit/Frameworks/README.md) (có đủ lệnh, version và commit nguồn).
2. Trang gọi thêm API thì thêm đúng cặp method + đường dẫn vào `RewardsBridge` hoặc `CollectionBridge`.
3. Chạy `make check` đầy đủ.
4. Thử tay trên simulator với dev: mở hai trang, đổi một món, đổi sáng / tối khi đang mở, tắt mạng rồi thử lại, đăng xuất khi đang mở.

Đổi hợp đồng (thêm callback, field cấu hình) thì sửa ở repo cross-platform trước, app cập nhật sau.
