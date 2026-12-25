// swift-tools-version: 6.2
import PackageDescription

/// Target có UI / ViewModel: mặc định chạy trên MainActor.
let mainActor: [SwiftSetting] = [.defaultIsolation(MainActor.self)]

let featureDeps: [Target.Dependency] = ["Types", "Localization", "DesignSystem", "Domain", "SharedState", "Navigation"]
// Types, Storage, Networking, Domain, AppData, *Domain, *Data KHÔNG dùng defaultIsolation: model / repository chạy ở mọi
// luồng. SharedState cũng không: store (SessionStore, FavouritesStore) tự ghi @MainActor, enum lồng bên trong vẫn nonisolated.

/// Thư mục nhóm của target trong `Sources/` và `Tests/` (CLAUDE.md, "Cấu trúc thư mục"). Tên module không phụ thuộc nhóm.
/// `DesignSystem`, `Localization`, `Navigation` đứng thẳng dưới `Sources/`: không có nhóm (`nil`).
enum Group: String {
    case core = "Core"  // hạ tầng không biết gì về app này
    case business = "Business"  // model, repository, trạng thái chung
    case features = "Features"
    case embedded = "Embedded"  // phần chung (Shared) và một target cầu nối cho mỗi trang đa nền tảng
    case app = "App"  // dựng và ghép app
}

/// `folder` mặc định trùng tên target; chỉ khác ở tính năng chia `Domain` / `Data` / `Presentation`.
func directory(_ group: Group?, _ folder: String) -> String {
    group.map { "\($0.rawValue)/\(folder)" } ?? folder
}

func target(
    _ group: Group?, _ name: String, _ dependencies: [Target.Dependency] = [], folder: String? = nil,
    resources: [Resource]? = nil, swiftSettings: [SwiftSetting]? = nil
) -> Target {
    .target(
        name: name, dependencies: dependencies, path: "Sources/\(directory(group, folder ?? name))",
        resources: resources, swiftSettings: swiftSettings)
}

/// Test của target `<name>`: `Tests/<nhóm>/<name>Tests`.
func tests(
    _ group: Group?, _ name: String, _ dependencies: [Target.Dependency] = [], folder: String? = nil,
    resources: [Resource]? = nil, swiftSettings: [SwiftSetting]? = nil
) -> Target {
    .testTarget(
        name: "\(name)Tests", dependencies: [.byName(name: name)] + dependencies,
        path: "Tests/\(directory(group, folder ?? "\(name)Tests"))", resources: resources, swiftSettings: swiftSettings)
}

/// Tính năng gọn trong một target: `Features/Feature<X>/`.
let featureNames = [
    "Onboarding", "Auth", "Home", "Details", "Explore", "Favourite", "Profile", "Credit", "Shop",
].map { "Feature\($0)" }

/// Tính năng có dữ liệu riêng: ba target `<X>Domain`, `<X>Data`, `Feature<X>` trong `Features/Feature<X>/`.
/// Chỉ `AppShell` phụ thuộc `<X>Data`.
let dataFeatures = ["Quiz", "Chat"]
let allFeatureNames = featureNames + dataFeatures.map { "Feature\($0)" }

func dataFeatureTargets(_ name: String) -> [Target] {
    let feature = "Feature\(name)"
    return [
        target(.features, "\(name)Domain", ["Types", "Domain"], folder: "\(feature)/Domain"),
        target(
            .features, "\(name)Data", ["Types", "Networking", "Domain", "AppData", .byName(name: "\(name)Domain")],
            folder: "\(feature)/Data"),
        target(
            .features, feature, featureDeps + [.byName(name: "\(name)Domain")], folder: "\(feature)/Presentation",
            swiftSettings: mainActor),
    ]
}

func dataFeatureTests(_ name: String) -> [Target] {
    let feature = "Feature\(name)"
    return [
        tests(.features, "\(name)Data", ["AppData", "TestSupport"], folder: "\(feature)/Data"),
        tests(.features, feature, ["TestSupport"], folder: "\(feature)/Presentation", swiftSettings: mainActor),
    ]
}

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
        target(.core, "Types"),
        target(.core, "Storage"),
        target(.core, "Networking", ["Types"]),

        target(nil, "DesignSystem", ["Types", "Localization"], swiftSettings: mainActor),
        target(nil, "Localization", ["Types"], resources: [.process("Resources")]),
        target(nil, "Navigation", ["Types", "Domain"], swiftSettings: mainActor),

        target(.business, "Domain", ["Types"]),
        target(.business, "AppData", ["Types", "Storage", "Networking", "Domain"], folder: "Data"),
        target(.business, "SharedState", ["Types", "Storage", "Domain"]),
    ] + featureNames.map { target(.features, $0, featureDeps, swiftSettings: mainActor) }
        + dataFeatures.flatMap(dataFeatureTargets) + [
            target(
                .app, "AppShell",
                featureDeps + ["Storage", "Networking", "AppData", "EmbeddedShared"]
                    + dataFeatures.flatMap { [.byName(name: "\($0)Domain"), .byName(name: "\($0)Data")] }
                    + allFeatureNames.map { .byName(name: $0) },
                swiftSettings: mainActor),
            // Trang CMP (I25): cầu nối IosHostApi qua HTTPClient. Target duy nhất dùng PokePokeRewards (Frameworks/README.md).
            .binaryTarget(name: "PokePokeRewards", path: "Frameworks/PokePokeRewards.xcframework"),
            // Phần chung của mọi trang nhúng, không link framework nào: AppShell dùng được.
            target(.embedded, "EmbeddedShared", ["Networking"], folder: "Shared", swiftSettings: mainActor),
            target(.embedded, "RewardsHost", ["Types", "Networking", "PokePokeRewards"]),
            // Chỉ test target được phụ thuộc: không thuộc nhóm nào.
            target(
                nil, "TestSupport",
                ["Types", "Storage", "Domain", "Networking"]
                    + dataFeatures.map { .byName(name: "\($0)Domain") }),

            tests(.core, "Types"),
            tests(.core, "Storage", ["TestSupport"]),
            tests(.core, "Networking", ["TestSupport"]),
            tests(nil, "DesignSystem", swiftSettings: mainActor),
            tests(nil, "Localization"),
            tests(nil, "Navigation", ["Domain"], swiftSettings: mainActor),
            tests(.business, "AppData", ["SharedState", "TestSupport"], folder: "DataTests", resources: [.copy("Fixtures")]),
            tests(.business, "SharedState", ["TestSupport"]),
        ] + featureNames.map { tests(.features, $0, ["TestSupport"], swiftSettings: mainActor) }
        + dataFeatures.flatMap(dataFeatureTests) + [
            tests(.app, "AppShell", ["AppData", "TestSupport"], swiftSettings: mainActor),
            tests(.embedded, "RewardsHost", ["AppData", "TestSupport"]),
        ]
)
