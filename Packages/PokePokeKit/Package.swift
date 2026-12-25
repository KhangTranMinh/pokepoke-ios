// swift-tools-version: 6.2
import PackageDescription

/// Target có UI / ViewModel: mặc định chạy trên MainActor.
let mainActor: [SwiftSetting] = [.defaultIsolation(MainActor.self)]

let featureDeps: [Target.Dependency] = ["Core", "Localization", "DesignSystem", "Domain", "AppState", "Navigation"]
// Domain, Core, Networking, AppCommon, AppData KHÔNG dùng defaultIsolation: model / repository chạy ở mọi luồng.
// AppState cũng không: store (SessionStore, FavouritesStore) tự ghi @MainActor, enum lồng bên trong vẫn nonisolated.

/// Thư mục nhóm của target trong `Sources/` và `Tests/` (CLAUDE.md, "Cấu trúc thư mục"). Tên module không đổi.
enum Group: String {
    case core = "Core"  // hạ tầng không biết gì về app này
    case common = "Common"  // dùng chung giữa các feature, biết về app
    case business = "Business"  // model, repository
    case features = "Features"
    case app = "App"  // dựng và ghép app
}

func target(
    _ group: Group, _ name: String, _ dependencies: [Target.Dependency] = [], resources: [Resource]? = nil,
    swiftSettings: [SwiftSetting]? = nil
) -> Target {
    .target(
        name: name, dependencies: dependencies, path: "Sources/\(group.rawValue)/\(name)", resources: resources,
        swiftSettings: swiftSettings)
}

/// Test của target `<name>`: `Tests/<nhóm>/<name>Tests`.
func tests(
    _ group: Group, _ name: String, _ dependencies: [Target.Dependency] = [], resources: [Resource]? = nil,
    swiftSettings: [SwiftSetting]? = nil
) -> Target {
    .testTarget(
        name: "\(name)Tests", dependencies: [.byName(name: name)] + dependencies,
        path: "Tests/\(group.rawValue)/\(name)Tests", resources: resources, swiftSettings: swiftSettings)
}

let featureNames = [
    "Onboarding", "Auth", "Home", "Details", "Explore", "Favourite", "Profile", "Credit", "Quiz", "Chat", "Store",
].map { "Feature\($0)" }

let package = Package(
    name: "PokePokeKit",
    defaultLocalization: "en",
    platforms: [.iOS(.v18)],
    products: [
        // Hai product → Xcode đặt tên scheme của package là "PokePokeKit-Package" (Makefile dùng tên này).
        .library(name: "AppShell", targets: ["AppShell"]),
        // Riêng để chỉ App target (và RewardsHostTests) link framework CMP.
        .library(name: "RewardsHost", targets: ["RewardsHost"]),
    ],
    targets: [
        target(.core, "Core"),
        target(.core, "Networking", ["Core"]),

        target(.common, "AppCommon", ["Networking"]),
        target(.common, "AppState", ["Core", "Domain"]),
        target(.common, "Navigation", ["Core", "Domain"], swiftSettings: mainActor),
        target(.common, "DesignSystem", ["Core", "Localization"], swiftSettings: mainActor),
        target(.common, "Localization", ["Core"], resources: [.process("Resources")]),

        target(.business, "Domain", ["Core"]),
        target(.business, "AppData", ["Core", "Networking", "AppCommon", "Domain"]),
    ] + featureNames.map { target(.features, $0, featureDeps, swiftSettings: mainActor) } + [
        target(
            .app, "AppShell",
            featureDeps + ["Networking", "AppCommon", "AppData"] + featureNames.map { .byName(name: $0) },
            swiftSettings: mainActor),
        // Trang CMP (I25): cầu nối IosHostApi qua HTTPClient. Target duy nhất dùng PokePokeRewards (Frameworks/README.md).
        .binaryTarget(name: "PokePokeRewards", path: "Frameworks/PokePokeRewards.xcframework"),
        target(.app, "RewardsHost", ["Core", "Networking", "PokePokeRewards"]),
        // Chỉ test target được phụ thuộc: không thuộc nhóm nào.
        .target(name: "TestSupport", dependencies: ["Core", "Domain", "Networking", "Navigation"], path: "Sources/TestSupport"),

        tests(.core, "Core", ["TestSupport"]),
        tests(.core, "Networking", ["TestSupport"]),
        tests(.common, "AppCommon", ["Networking", "TestSupport"]),
        tests(.common, "AppState", ["TestSupport"]),
        tests(.common, "Navigation", ["Domain"], swiftSettings: mainActor),
        tests(.common, "DesignSystem", swiftSettings: mainActor),
        tests(.common, "Localization"),
        tests(.business, "AppData", ["AppCommon", "AppState", "TestSupport"], resources: [.copy("Fixtures")]),
    ] + featureNames.map { tests(.features, $0, ["TestSupport"], swiftSettings: mainActor) } + [
        tests(.app, "AppShell", ["AppCommon", "TestSupport"], swiftSettings: mainActor),
        tests(.app, "RewardsHost", ["AppCommon", "TestSupport"]),
    ]
)
