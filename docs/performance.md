# Đo tốc độ mở app và mở trang

> Trạng thái: **kế hoạch** (2026-12-31), chưa code. Task: I54, I55 ([tasks.md](tasks.md)). Bên Android: `../pokepoke-android/docs/design/performance.md` (T78, T79).

## 1. Câu hỏi cần trả lời

1. App mở nguội mất bao lâu, chậm ở bước nào?
2. Mở trang **CMP** (kho quà) và **Flutter** (bộ sưu tập) chậm hơn trang **native** (quiz) bao nhiêu?

iOS không có thứ tương đương Baseline Profile: Swift đã biên dịch sẵn. Muốn mở nhanh hơn thì giảm việc lúc khởi động (`AppContainer.live`) và số framework động phải nạp.

Chỉ so các trang **trong cùng một máy**, rồi so tỉ lệ chênh với Android. Không so thẳng mili giây giữa hai nền tảng.

## 2. Thành phần

- Target UI test riêng `PokePokePerfTests` và scheme riêng, chạy cấu hình **QA Release**, không gắn debugger. Lệnh `make perf`. **Không** nằm trong `make check`, `make check-fast`, CI. Lần đầu không đặt ngưỡng đỏ / xanh.
- QA có debug tool nên số cao hơn Prod: chỉ dùng để so trước / sau và so các trang với nhau.
- Bản Release không có backend giả (`UITestNetworkStub` chỉ có ở Debug) nên app gọi server qa thật. Điểm kết thúc của phép đo không được phụ thuộc mạng.
- **Không dùng `-uitest-reset`:** nó xóa cài đặt và chuyển SwiftData sang bộ nhớ, đo ra không giống app thật. Bước chuẩn bị: qua onboarding và hộp thoại quyền thông báo một lần, mở Home một lần để có cache.

## 3. Đo gì

| Phép đo | Cách đo | Task |
|---|---|---|
| Mở nguội tới khung hình đầu | `XCTApplicationLaunchMetric()` | I54 |
| Mở nguội tới khi dùng được | `XCTApplicationLaunchMetric(waitUntilResponsive: true)` | I54 |
| Lúc tạo app tới khi Home có danh sách (từ cache) | `OSSignposter` + `XCTOSSignpostMetric` | I54 |
| Cuộn danh sách Home | `XCTOSSignpostMetric.scrollingAndDecelerationMetric` | I54 |
| Bấm thẻ Explore tới khung hình đầu của quiz / CMP / Flutter | `OSSignposter` + `XCTOSSignpostMetric`; tách "lần đầu trong tiến trình" và "các lần sau" | I55 |

Mỗi phép đo mở app hoặc mở trang lặp 10 lần, cuộn 5 lần. Signpost chỉ đánh dấu, không đổi hành vi, nên để ở mọi môi trường.

**Khung hình đầu** là trạng thái đang tải của trang, không chờ dữ liệu. Phải định nghĩa giống nhau cho cả ba trang:

- Flutter: `FlutterViewController` có `setFlutterViewDidRenderCallback`, nhưng `CollectionViewController` của thư viện giữ nó private. Thử lấy từ `children` trước; không được thì thêm callback ở repo cross-platform thành task riêng.
- CMP: chưa rõ có sự kiện tương đương không. I55 tìm **đầu tiên**; không có thì cũng cần callback từ thư viện. Không dùng `onScreenViewed` thay thế khi chưa chứng minh nó báo sau khi đã vẽ.

## 4. Máy đo

| | Simulator | iPhone thật |
|---|---|---|
| I54 (mở app, cuộn) | Chạy được; chỉ để kiểm lệnh và so trước / sau | Số đáng tin |
| I55, quiz và CMP | Chạy được; chỉ để tham khảo | **Chưa build được** |
| I55, Flutter | **Không dùng số này**: slice simulator là bản debug (JIT), Flutter không có bản release cho simulator | **Chưa build được** |

Để đo trên iPhone thật cần đủ ba thứ:

1. `PokePokeRewards.xcframework` có slice `ios-arm64` (việc đang nằm ở "Để sau" trong tasks.md, làm ở `pokepoke-crossplatform`). Hiện thiếu slice này thì **cả app** không build được cho máy thật.
2. Ký app: project đang để `CODE_SIGN_IDENTITY: "-"`, không có team.
3. Một iPhone chạy iOS 18 trở lên.

Vì vậy **kết luận so CMP / Flutter / native của I55 chờ máy thật.** I54 làm trước được trên simulator.

I55 còn cần đăng nhập Google tay một lần và bật cờ `quiz`, `rewards`, `collection` trên qa. Kiểm trước rằng lệnh đo giữ nguyên phiên đăng nhập; thiếu điều kiện thì test dừng với thông báo rõ, không ra số sai.

## 5. Kết quả

Bảng số ở cuối file này: ngày, máy, iOS, commit, trung vị và khoảng min–max. Ghi rõ nếu là simulator. Chỗ chậm thì xem bằng Instruments (App Launch, Time Profiler) và ghi bước gây chậm.
