# Khung project (I01) — file đã chạy thử

> Mọi file dưới đây đã được dựng và chạy `make check` xanh trên máy user (Xcode 27.3, XcodeGen 2.49.1, 2026-12-15): build 3 cấu hình Debug, chạy test của package trên simulator, chạy UI test. **Copy nguyên văn**, chỉ sửa khi task yêu cầu. Nếu phải lệch (vd. Xcode khác version), ghi `docs/decisions.md`.

## 1. Cây thư mục sau I01

```
project.yml
Makefile
scripts/simulator.sh
configs/Dev.xcconfig  configs/QA.xcconfig  configs/Prod.xcconfig
App/Info.plist  App/PokePokeApp.swift
UITests/LaunchTests.swift
Packages/PokePokeKit/Package.swift
Packages/PokePokeKit/Sources/<Target>/...        (16 target, §3; từ I31b: Sources/<Nhóm>/<Target>/, plan.md §4.1)
Packages/PokePokeKit/Tests/<Target>Tests/...     (14 test target; từ I31b: Tests/<Nhóm>/<Target>Tests/)
.github/workflows/ci.yml
.gitignore                                       (thêm dòng build/ — §8)
```

## 2. `project.yml`

- **I18:** `App/Assets.xcassets` (chỉ `AccentColor`), `App/AppIcon.icon`, `App/AppIcon-Dev.icon`, `App/AppIcon-QA.icon` (I19: Icon Composer nhiều lớp `ball.png` + `band-*.png`, nền Light / Dark trong `icon.json`; sinh bằng `xcrun swift scripts/make-icons.swift`; xcodegen nhận `.icon` là `wrapper.icon` và đưa vào resources, không cần khai thêm) và `App/PrivacyInfo.xcprivacy` nằm trong `sources: [App]` nên xcodegen tự đưa vào resources của target `PokePoke`; mỗi xcconfig đặt `ASSETCATALOG_COMPILER_APPICON_NAME`.
- 6 cấu hình (`Dev|QA|Prod` × `Debug|Release`), mỗi cấu hình gắn một xcconfig; 3 scheme `PokePoke-Dev|QA|Prod`. Chỉ scheme Dev chạy UI test.
- Ký cho simulator: `CODE_SIGN_IDENTITY: "-"`, không team. Đã kiểm: app chạy, Keychain hoạt động.
- `GoogleSignIn` 10.1.0 (`exactVersion`) chỉ gắn vào App target. Lần build đầu tải package (~1 phút, cần mạng). `Package.resolved` nằm trong `.xcodeproj` (không commit) — chấp nhận vì version đã pin chính xác.

```yaml
name: PokePoke
options:
  bundleIdPrefix: com.khangtm
  deploymentTarget:
    iOS: "18.0"
  createIntermediateGroups: true
configs:
  Dev Debug: debug
  Dev Release: release
  QA Debug: debug
  QA Release: release
  Prod Debug: debug
  Prod Release: release
configFiles:
  Dev Debug: configs/Dev.xcconfig
  Dev Release: configs/Dev.xcconfig
  QA Debug: configs/QA.xcconfig
  QA Release: configs/QA.xcconfig
  Prod Debug: configs/Prod.xcconfig
  Prod Release: configs/Prod.xcconfig
settings:
  base:
    SWIFT_VERSION: "6.0"
    MARKETING_VERSION: "0.1.0"
    CURRENT_PROJECT_VERSION: "1"
    CODE_SIGN_STYLE: Manual
    CODE_SIGN_IDENTITY: "-"
    DEVELOPMENT_TEAM: ""
    TARGETED_DEVICE_FAMILY: "1,2"
    ENABLE_USER_SCRIPT_SANDBOXING: YES
packages:
  PokePokeKit:
    path: Packages/PokePokeKit
  GoogleSignIn:
    url: https://github.com/google/GoogleSignIn-iOS
    exactVersion: 10.1.0
targets:
  PokePoke:
    type: application
    platform: iOS
    sources: [App]
    settings:
      base:
        INFOPLIST_FILE: App/Info.plist
        GENERATE_INFOPLIST_FILE: NO
    dependencies:
      - package: PokePokeKit
        product: AppShell
      - package: GoogleSignIn
        product: GoogleSignIn
  PokePokeUITests:
    type: bundle.ui-testing
    platform: iOS
    sources: [UITests]
    settings:
      base:
        GENERATE_INFOPLIST_FILE: YES
        PRODUCT_BUNDLE_IDENTIFIER: com.khangtm.pokepoke.uitests
    dependencies:
      - target: PokePoke
    # UI test chạy với cấu hình Dev Debug của scheme PokePoke-Dev.
schemes:
  PokePoke-Dev:
    build: { targets: { PokePoke: all, PokePokeUITests: [test] } }
    run: { config: Dev Debug }
    test: { config: Dev Debug, targets: [PokePokeUITests] }
    profile: { config: Dev Release }
    analyze: { config: Dev Debug }
    archive: { config: Dev Release }
  PokePoke-QA:
    build: { targets: { PokePoke: all } }
    run: { config: QA Debug }
    test: { config: QA Debug }
    profile: { config: QA Release }
    analyze: { config: QA Debug }
    archive: { config: QA Release }
  PokePoke-Prod:
    build: { targets: { PokePoke: all } }
    run: { config: Prod Debug }
    test: { config: Prod Debug }
    profile: { config: Prod Release }
    analyze: { config: Prod Debug }
    archive: { config: Prod Release }
```

## 3. `Packages/PokePokeKit/Package.swift`

> Khối code dưới đây là bản I01. Cây thư mục và tên module hiện tại (từ I31c): [plan.md](plan.md) §4, §4.1; đúng nhất là file `Package.swift` trong repo.

- `swift-tools-version: 6.2` (cần cho `.defaultIsolation(MainActor.self)`): target UI / ViewModel mặc định chạy trên MainActor, không phải viết `@MainActor` khắp nơi. Target **không** có setting này (`Core`, `Localization`, `Networking`, `Domain`, `AppData`, `AppState`, `TestSupport`) là code thường: kiểu public phải `Sendable` khi đi qua actor.
- **Từ I25 có hai product** (`AppShell`, `RewardsHost`) → scheme của package tên `PokePokeKit-Package` (Makefile dùng). Các file mẫu bên dưới là bản I00, chưa có phần này (decisions.md, I25).
- Tên target: không dùng `Network` (trùng framework Apple) hay `Data` (trùng `Foundation.Data`).
- Thư mục fixture của test tên `Fixtures` (không phải `Resources`: tên đó làm codesign bundle test lỗi "bundle format unrecognized").

```swift
// swift-tools-version: 6.2
import PackageDescription

/// Target có UI / ViewModel: mặc định chạy trên MainActor.
let mainActor: [SwiftSetting] = [.defaultIsolation(MainActor.self)]

let featureDeps: [Target.Dependency] = ["Core", "Localization", "DesignSystem", "Domain", "AppState", "Navigation"]
// Domain, Core, Networking, AppData KHÔNG dùng defaultIsolation: model / repository chạy ở mọi luồng.
// AppState cũng không: store (SessionStore, FavouritesStore) tự ghi @MainActor, enum lồng bên trong vẫn nonisolated.

let package = Package(
    name: "PokePokeKit",
    defaultLocalization: "en",
    platforms: [.iOS(.v18)],
    products: [
        // Chỉ MỘT product, để scheme của package tên "PokePokeKit" (Makefile dùng tên này).
        .library(name: "AppShell", targets: ["AppShell"]),
    ],
    targets: [
        .target(name: "Core"),
        .target(name: "Localization", dependencies: ["Core"], resources: [.process("Resources")]),
        .target(name: "DesignSystem", dependencies: ["Core", "Localization"], swiftSettings: mainActor),
        .target(name: "Networking", dependencies: ["Core"]),
        .target(name: "Domain", dependencies: ["Core"]),
        .target(name: "AppData", dependencies: ["Core", "Networking", "Domain"]),
        .target(name: "AppState", dependencies: ["Core", "Domain"]),
        .target(name: "Navigation", dependencies: ["Core"], swiftSettings: mainActor),
        .target(name: "FeatureOnboarding", dependencies: featureDeps, swiftSettings: mainActor),
        .target(name: "FeatureAuth", dependencies: featureDeps, swiftSettings: mainActor),
        .target(name: "FeatureHome", dependencies: featureDeps, swiftSettings: mainActor),
        .target(name: "FeatureDetails", dependencies: featureDeps, swiftSettings: mainActor),
        .target(name: "FeatureFavourite", dependencies: featureDeps, swiftSettings: mainActor),
        .target(name: "FeatureProfile", dependencies: featureDeps, swiftSettings: mainActor),
        .target(
            name: "AppShell",
            dependencies: featureDeps + ["Networking", "AppData", "FeatureOnboarding", "FeatureAuth", "FeatureHome",
                                         "FeatureDetails", "FeatureFavourite", "FeatureProfile"],
            swiftSettings: mainActor
        ),
        .target(name: "TestSupport", dependencies: ["Core", "Domain", "Networking", "Navigation"]),

        .testTarget(name: "CoreTests", dependencies: ["Core"]),
        .testTarget(name: "LocalizationTests", dependencies: ["Localization"]),
        .testTarget(name: "DesignSystemTests", dependencies: ["DesignSystem"], swiftSettings: mainActor),
        .testTarget(name: "NetworkingTests", dependencies: ["Networking", "TestSupport"]),
        .testTarget(name: "AppStateTests", dependencies: ["AppState", "TestSupport"]),
        .testTarget(name: "AppDataTests", dependencies: ["AppData", "TestSupport"], resources: [.copy("Fixtures")]),
        .testTarget(name: "NavigationTests", dependencies: ["Navigation"], swiftSettings: mainActor),
        .testTarget(name: "FeatureOnboardingTests", dependencies: ["FeatureOnboarding", "TestSupport"], swiftSettings: mainActor),
        .testTarget(name: "FeatureAuthTests", dependencies: ["FeatureAuth", "TestSupport"], swiftSettings: mainActor),
        .testTarget(name: "FeatureHomeTests", dependencies: ["FeatureHome", "TestSupport"], swiftSettings: mainActor),
        .testTarget(name: "FeatureDetailsTests", dependencies: ["FeatureDetails", "TestSupport"], swiftSettings: mainActor),
        .testTarget(name: "FeatureFavouriteTests", dependencies: ["FeatureFavourite", "TestSupport"], swiftSettings: mainActor),
        .testTarget(name: "FeatureProfileTests", dependencies: ["FeatureProfile", "TestSupport"], swiftSettings: mainActor),
        .testTarget(name: "AppShellTests", dependencies: ["AppShell", "TestSupport"], swiftSettings: mainActor),
    ]
)
```

Mỗi target I01 có một file giữ chỗ (`public enum <Target>Module {}`), mỗi test target một test:

```swift
// Packages/PokePokeKit/Tests/AppStateTests/AppStateSmokeTests.swift (tương tự cho mọi test target)
import Testing
@testable import AppState

@Test("module builds")
func moduleBuilds() {
    #expect(Bool(true))
}
```

`AppDataTests` có thêm `Fixtures/placeholder.json` (`{}`) để `resources: [.copy("Fixtures")]` hợp lệ, và test đọc fixture:

```swift
import Foundation
import Testing
@testable import AppData

@Test("fixture files are readable")
func fixtureReadable() throws {
    let url = try #require(Bundle.module.url(forResource: "placeholder", withExtension: "json", subdirectory: "Fixtures"))
    #expect(try Data(contentsOf: url).count > 0)
}
```

`Localization` có `Sources/Localization/Resources/Localizable.xcstrings` = copy [`docs/resources/Localizable.xcstrings`](resources/Localizable.xcstrings) ngay từ I01 (`.process("Resources")` cần thư mục có file).

## 4. Cấu hình môi trường

`configs/Dev.xcconfig` (QA / Prod giống hệt, thay giá trị theo bảng plan.md §5):

```
// Cấu hình Dev. Không chứa bí mật (client ID OAuth không phải bí mật).
// URL viết "https:/$()/..." vì "//" mở đầu comment trong xcconfig.
PRODUCT_BUNDLE_IDENTIFIER = com.khangtm.pokepoke.dev
APP_DISPLAY_NAME = PokePoke Dev
ENV_NAME = dev
BASE_URL = https:/$()/dev.pokepoke-khang.duckdns.org/
DEEPLINK_SCHEME = pokepoke-dev
// Web client ID của Google Cloud project (giống app Android): làm serverClientID.
GOOGLE_SERVER_CLIENT_ID = 477109968891-l27b8p3qsflh5tjtehs2jpmvqashm6up.apps.googleusercontent.com
// iOS client ID + reversed (URL scheme callback): user tạo ở task I10. Để trống tới lúc đó.
GOOGLE_IOS_CLIENT_ID =
GOOGLE_REVERSED_CLIENT_ID =
```

`configs/QA.xcconfig`:

```
// Cấu hình QA. Không chứa bí mật (client ID OAuth không phải bí mật).
// URL viết "https:/$()/..." vì "//" mở đầu comment trong xcconfig.
PRODUCT_BUNDLE_IDENTIFIER = com.khangtm.pokepoke.qa
APP_DISPLAY_NAME = PokePoke QA
ENV_NAME = qa
BASE_URL = https:/$()/qa.pokepoke-khang.duckdns.org/
DEEPLINK_SCHEME = pokepoke-qa
// Web client ID của Google Cloud project (giống app Android): làm serverClientID.
GOOGLE_SERVER_CLIENT_ID = 477109968891-l27b8p3qsflh5tjtehs2jpmvqashm6up.apps.googleusercontent.com
// iOS client ID + reversed (URL scheme callback): user tạo ở task I10. Để trống tới lúc đó.
GOOGLE_IOS_CLIENT_ID =
GOOGLE_REVERSED_CLIENT_ID =
```

`configs/Prod.xcconfig`:

```
// Cấu hình Prod. Không chứa bí mật (client ID OAuth không phải bí mật).
// URL viết "https:/$()/..." vì "//" mở đầu comment trong xcconfig.
PRODUCT_BUNDLE_IDENTIFIER = com.khangtm.pokepoke
APP_DISPLAY_NAME = PokePoke
ENV_NAME = prod
BASE_URL = https:/$()/pokepoke-khang.duckdns.org/
DEEPLINK_SCHEME = pokepoke
// Web client ID của Google Cloud project (giống app Android): làm serverClientID.
GOOGLE_SERVER_CLIENT_ID = 702504399810-migqersqv7ipiuv8hc9a6mhhp8ff9tkv.apps.googleusercontent.com
// iOS client ID + reversed (URL scheme callback): user tạo ở task I10. Để trống tới lúc đó.
GOOGLE_IOS_CLIENT_ID =
GOOGLE_REVERSED_CLIENT_ID =
```

`App/Info.plist` (giá trị `$(...)` được Xcode thay từ xcconfig lúc build; URL scheme rỗng của Google trước I10 vẫn build được):

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key><string>en</string>
	<key>CFBundleDisplayName</key><string>$(APP_DISPLAY_NAME)</string>
	<key>CFBundleExecutable</key><string>$(EXECUTABLE_NAME)</string>
	<key>CFBundleIdentifier</key><string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
	<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
	<key>CFBundleName</key><string>$(PRODUCT_NAME)</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>$(MARKETING_VERSION)</string>
	<key>CFBundleVersion</key><string>$(CURRENT_PROJECT_VERSION)</string>
	<key>CFBundleLocalizations</key><array><string>en</string><string>vi</string></array>
	<key>UILaunchScreen</key><dict/>
	<key>UIApplicationSupportsIndirectInputEvents</key><true/>
	<key>UISupportedInterfaceOrientations</key><array><string>UIInterfaceOrientationPortrait</string><string>UIInterfaceOrientationLandscapeLeft</string><string>UIInterfaceOrientationLandscapeRight</string></array>
	<key>UISupportedInterfaceOrientations~ipad</key><array><string>UIInterfaceOrientationPortrait</string><string>UIInterfaceOrientationPortraitUpsideDown</string><string>UIInterfaceOrientationLandscapeLeft</string><string>UIInterfaceOrientationLandscapeRight</string></array>
	<key>CFBundleURLTypes</key>
	<array>
		<dict>
			<key>CFBundleURLName</key><string>deeplink</string>
			<key>CFBundleURLSchemes</key><array><string>$(DEEPLINK_SCHEME)</string></array>
		</dict>
		<dict>
			<key>CFBundleURLName</key><string>google-sign-in</string>
			<key>CFBundleURLSchemes</key><array><string>$(GOOGLE_REVERSED_CLIENT_ID)</string></array>
		</dict>
	</array>
	<key>ENV_NAME</key><string>$(ENV_NAME)</string>
	<key>BASE_URL</key><string>$(BASE_URL)</string>
	<key>DEEPLINK_SCHEME</key><string>$(DEEPLINK_SCHEME)</string>
	<key>GOOGLE_IOS_CLIENT_ID</key><string>$(GOOGLE_IOS_CLIENT_ID)</string>
	<key>GOOGLE_SERVER_CLIENT_ID</key><string>$(GOOGLE_SERVER_CLIENT_ID)</string>
</dict>
</plist>
```

`Packages/PokePokeKit/Sources/App/AppShell/Config/AppConfig.swift` (khối code là bản I01: nay là `public nonisolated struct` trong `AppShell`):

```swift
import Foundation

/// Giá trị theo môi trường, đọc từ Info.plist (giá trị gốc ở configs/*.xcconfig).
public struct AppConfig: Sendable, Equatable {
    public let envName: String            // "dev" | "qa" | "prod"
    public let baseURL: URL               // có "/" cuối
    public let deeplinkScheme: String
    public let googleIOSClientID: String?     // nil khi chưa cấu hình (trước I10)
    public let googleServerClientID: String
    public let appVersion: String         // CFBundleShortVersionString
    public let buildNumber: Int           // CFBundleVersion

    public init(envName: String, baseURL: URL, deeplinkScheme: String, googleIOSClientID: String?,
                googleServerClientID: String, appVersion: String, buildNumber: Int) {
        self.envName = envName
        self.baseURL = baseURL
        self.deeplinkScheme = deeplinkScheme
        self.googleIOSClientID = googleIOSClientID
        self.googleServerClientID = googleServerClientID
        self.appVersion = appVersion
        self.buildNumber = buildNumber
    }

    /// Thiếu key bắt buộc = lỗi cấu hình build → dừng app ngay (preconditionFailure), không đoán giá trị.
    public static func fromInfoPlist(_ bundle: Bundle = .main) -> AppConfig {
        func optional(_ key: String) -> String? {
            guard let value = bundle.object(forInfoDictionaryKey: key) as? String, !value.isEmpty else { return nil }
            return value
        }
        func required(_ key: String) -> String {
            guard let value = optional(key) else { preconditionFailure("Info.plist thiếu \(key)") }
            return value
        }
        guard let url = URL(string: required("BASE_URL")) else { preconditionFailure("BASE_URL sai") }
        return AppConfig(
            envName: required("ENV_NAME"),
            baseURL: url,
            deeplinkScheme: required("DEEPLINK_SCHEME"),
            googleIOSClientID: optional("GOOGLE_IOS_CLIENT_ID"),
            googleServerClientID: required("GOOGLE_SERVER_CLIENT_ID"),
            appVersion: required("CFBundleShortVersionString"),
            buildNumber: Int(required("CFBundleVersion")) ?? 0
        )
    }
}
```

Kiểm sau build (giá trị phải đúng từng cấu hình):

```sh
for c in "Dev Debug" "QA Debug" "Prod Debug"; do
  p="build/DerivedData/Build/Products/$c-iphonesimulator/PokePoke.app/Info.plist"
  echo "$c: $(plutil -extract CFBundleIdentifier raw "$p") $(plutil -extract BASE_URL raw "$p")"
done
```

## 5. `Makefile` + `scripts/simulator.sh`

Simulator: tự lấy iPhone đầu tiên có sẵn; ghi đè `make check SIM="iPhone 17"`. Chọn tên trong `Makefile` bằng script riêng vì dấu `(` trong `$(shell ...)` làm `make` báo lỗi "unterminated call".

> **I31a:** `make lint` chạy thêm `scripts/check-structure.sh` (plan.md §4.1).
>
> **I18:** `Makefile` thêm `make format` / `make lint` (swift-format, cấu hình `.swift-format`) và `check` chạy `lint` đầu tiên; bản dưới là bản gốc I01.
>
> **2026-12-25, rút ngắn test** (`make test-ui` 251 → 128 giây, máy M-series 10 nhân, không bỏ test nào):
> - `make boot` bật sẵn simulator và để bật giữa các lệnh.
> - `debugEnabled: false` ở `test` của scheme Dev (`project.yml`): không gắn LLDB.
> - UI test chờ bằng `appears(timeout:)` (`UITests/UITestSupport.swift`), không gọi thẳng `waitForExistence`; chờ biến mất bằng `waitForNonExistence`.
> - Đã thử `-parallel-testing-worker-count 3`: 353 giây, chậm hơn, vì mỗi lần chạy Xcode tạo và khởi động lại các bản sao simulator. Không dùng.

```make
SIM ?= $(shell scripts/simulator.sh)
DEST = platform=iOS Simulator,name=$(SIM)
DERIVED = build/DerivedData
XCB = xcodebuild -derivedDataPath $(DERIVED) -quiet

.PHONY: generate build test-unit test-ui test check clean
generate:
	@command -v xcodegen >/dev/null || { echo "Thiếu xcodegen: brew install xcodegen"; exit 1; }
	xcodegen generate --quiet
build: generate
	for c in Dev QA Prod; do $(XCB) build -project PokePoke.xcodeproj -scheme PokePoke-$$c -configuration "$$c Debug" -destination 'generic/platform=iOS Simulator' || exit 1; done
test-unit:
	cd Packages/PokePokeKit && xcodebuild -derivedDataPath ../../$(DERIVED) -quiet test -scheme PokePokeKit -destination '$(DEST)'
test-ui: generate
	$(XCB) test -project PokePoke.xcodeproj -scheme PokePoke-Dev -destination '$(DEST)'
test: test-unit test-ui
check: build test
	@echo "make check: OK (simulator: $(SIM))"
clean:
	rm -rf build
```

```sh
#!/bin/sh
# In tên simulator iPhone đầu tiên có sẵn (vd. "iPhone 17"). Ghi đè bằng: make check SIM="iPhone 17"
xcrun simctl list devices available | grep -m1 -oE 'iPhone [^(]+' | sed 's/ *$//'
```

`chmod +x scripts/simulator.sh` (git giữ quyền chạy).

## 6. App target (I01)

```swift
// App/PokePokeApp.swift
import SwiftUI
import AppShell
import Core

@main
struct PokePokeApp: App {
    private let config = AppConfig.fromInfoPlist()
    var body: some Scene {
        WindowGroup { RootView(config: config) }
    }
}
```

```swift
// Packages/PokePokeKit/Sources/AppShell/RootView.swift — màn tạm của I01
import SwiftUI
import Core
import Localization

/// I01: màn hình tạm, hiện môi trường đang chạy. I06 thay bằng TabView + Router.
public struct RootView: View {
    private let config: AppConfig
    public init(config: AppConfig) { self.config = config }
    public var body: some View {
        VStack(spacing: 8) {
            Text(verbatim: config.envName).accessibilityIdentifier("env_name")
            Text(verbatim: config.baseURL.absoluteString).accessibilityIdentifier("base_url")
        }
    }
}
```

```swift
// UITests/LaunchTests.swift
import XCTest

final class LaunchTests: XCTestCase {
    @MainActor
    func testLaunchShowsDevEnvironment() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["env_name"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["env_name"].label, "dev")
        XCTAssertEqual(app.staticTexts["base_url"].label, "https://dev.pokepoke-khang.duckdns.org/")
    }
}
```

Từ I06 `App/PokePokeApp.swift` đổi sang dạng có `AppDelegate` (contracts.md §10.1).

## 7. CI — `.github/workflows/ci.yml`

Repo public nên runner macOS miễn phí, nhưng một lần `make check` mất ~15 phút, và máy Mac của GitHub có lúc phải xếp hàng rất lâu → **build trên GitHub đang tắt** (CI_SKIP): PR / push chạy job `build` trên `ubuntu-latest`, chỉ in một dòng, xanh trong vài giây (luật bảo vệ `main` vẫn cần check này). Mỗi PR bắt buộc kiểm ở máy (`make check-fast` hoặc `make check`, xem `CLAUDE.md`) và dán kết quả vào body; reviewer chạy lại. Muốn build thật: tab Actions → CI → Run workflow (chọn branch), hoặc
`GH_TOKEN=... gh workflow run ci.yml --ref <branch>` (luôn chạy trên macOS). Bật lại hẳn: đổi `'ubuntu-latest'` trong `runs-on` thành `'macos-latest'` + ghi `decisions.md`.

```yaml
name: CI

on:
  pull_request:
  push:
    branches: [main]
  workflow_dispatch:   # chạy tay (tab Actions → CI → Run workflow): luôn build thật trên macOS

concurrency:
  group: ci-${{ github.ref }}
  cancel-in-progress: true

jobs:
  build:
    # CI_SKIP (từ I01, 2026-12-16): PR / push KHÔNG build trên GitHub — job chạy trên ubuntu, chỉ in một dòng,
    # xanh trong vài giây, không phải chờ máy Mac (luật bảo vệ main vẫn cần check `build`).
    # Build thật ~15 phút / lần, trùng với `make check` agent + reviewer chạy ở máy → agent BẮT BUỘC
    # chạy `make check` ở máy và dán kết quả vào body PR.
    # Bật lại build thật cho mọi PR: đổi 'ubuntu-latest' ở dòng dưới thành 'macos-latest' + ghi decisions.md.
    runs-on: ${{ github.event_name == 'workflow_dispatch' && 'macos-latest' || 'ubuntu-latest' }}
    timeout-minutes: 60
    steps:
      - name: CI đang tắt
        if: runner.os != 'macOS'
        run: echo "CI_SKIP — build tắt trên GitHub, xem kết quả make check trong mô tả PR"
      - uses: actions/checkout@v4
        if: runner.os == 'macOS'
      - name: Chọn Xcode mới nhất
        if: runner.os == 'macOS'
        uses: maxim-lobanov/setup-xcode@v1
        with:
          xcode-version: latest-stable
      - name: Cài XcodeGen
        if: runner.os == 'macOS'
        run: brew install xcodegen
      - name: make check
        if: runner.os == 'macOS'
        run: make check
```

### Bảo vệ nhánh và cách merge (GitHub, từ 2026-12-25)

Giống Android. Đủ ở đây, không cần mở GitHub. Đổi cài đặt trên GitHub thì sửa mục này cùng lúc.

| Nơi | Nội dung |
|---|---|
| Ruleset `protect-main` (id `29566471`), áp dụng cho `main` và `release/**` | Bắt buộc PR (0 approval), check `build` xanh, **không** yêu cầu branch cập nhật theo `main` (strict tắt, không cần bấm "Update branch"); cấm push thẳng, force push, xoá; không ai được bypass, kể cả admin |
| Settings → General → Pull Requests | Chỉ **Create a merge commit** (tắt squash, rebase); tự xoá branch của PR sau khi merge (`release/**` không bị vì ruleset cấm xoá) |
| Workflow | Chỉ `ci.yml`. Không có phát hành |

- `main` có commit mới trong lúc chờ: chỉ cần `git rebase main` rồi `git push --force-with-lease` trên branch của task khi có xung đột hoặc cần code mới đó.
- Đổi tên job `build` trong `ci.yml` → phải sửa ruleset cùng lúc, nếu không mọi PR bị khoá.
- Sửa: `gh api repos/KhangTranMinh/pokepoke-ios/rulesets/29566471` (token cần quyền Administration).

## 8. `.gitignore`

Giữ nội dung hiện có, thêm:

```
# make / xcodebuild
build/
```

## 9. Lỗi đã gặp khi chạy thử (đừng lặp lại)

| Triệu chứng | Nguyên nhân | Cách đúng |
|---|---|---|
| `xcodebuild: error: ... does not contain a scheme named "PokePokeKit"` / `"PokePokeKit-Package"` | 1 product → scheme `PokePokeKit`; từ 2 product (I25) → `PokePokeKit-Package` | Dùng đúng tên (Makefile đã đúng) |
| `Makefile:1: *** unterminated call to function 'shell'` | `(` trong regex nằm trong `$(shell ...)` | Gọi `scripts/simulator.sh` |
| `codesign ... bundle format unrecognized` cho `PokePokeKit_AppDataTests.bundle` | Thư mục resource test tên `Resources` | Đặt tên `Fixtures` |
| `BASE_URL` trong app thành `https:` | `//` trong xcconfig là comment | Viết `https:/$()/host/` |
| `error: the following command failed with exit code 0 but produced no further output` | Nhiễu của `xcodebuild -quiet` khi build lại | Bỏ qua nếu kết thúc bằng `make check: OK` |
| `ld: warning: address=... AppCheckCore.o` | Cảnh báo của dependency GoogleSignIn | Bỏ qua |

