// swift-tools-version: 6.2
import PackageDescription

/// Target có UI / ViewModel: mặc định chạy trên MainActor.
let mainActor: [SwiftSetting] = [.defaultIsolation(MainActor.self)]

// Chỉ target có UI / ViewModel dùng defaultIsolation. Types, Storage, Networking, Domain, AppData, <X>Domain, <X>Data
// thì KHÔNG: model / repository chạy ở mọi luồng; store trong <X>Domain tự ghi @MainActor (enum lồng vẫn nonisolated).

/// Thư mục nhóm của target trong `Sources/` và `Tests/` (CLAUDE.md, "Cấu trúc thư mục"). Tên module không phụ thuộc nhóm.
/// `AppShell`, `DesignSystem`, `Localization`, `Navigation`, `ServerRules` đứng thẳng dưới `Sources/`: không có nhóm (`nil`).
enum Group: String {
    case core = "Core"  // hạ tầng không biết gì về app này
    case business = "Business"  // model, repository Pokémon (nhiều feature dùng)
    case features = "Features"
    case embedded = "Embedded"  // phần chung (Shared) và một target cầu nối cho mỗi trang đa nền tảng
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

/// Một feature = `Features/Feature<X>/`. Mỗi tầng là dependency **thêm** của target tầng đó; `nil` = không có tầng.
/// - `domain` → `<X>Domain` (model, protocol repository, store), đã có sẵn `Types`. Feature khác chỉ được dùng tầng này.
/// - `data` → `<X>Data` (DTO, cache, cài đặt), đã có sẵn `Types`, `Networking`, `<X>Domain`. Chỉ `AppShell` dùng.
/// - `screen` → `Feature<X>` (View, ViewModel; thư mục `Presentation/`), đã có sẵn `screenBase` và `<X>Domain` nếu có.
/// - `testLayers`: tầng nào có test và cần thêm gì (đã có sẵn `TestSupport`).
struct Feature {
    enum Layer: CaseIterable { case domain, data, screen }

    let name: String
    var domain: [Target.Dependency]? = nil
    var data: [Target.Dependency]? = nil
    var screen: [Target.Dependency]? = nil
    var testLayers: [Layer: [Target.Dependency]] = [:]

    static let screenBase: [Target.Dependency] = ["Types", "Localization", "DesignSystem", "Navigation"]

    var folder: String { "Feature\(name)" }

    func module(_ layer: Layer) -> String {
        switch layer {
        case .domain: "\(name)Domain"
        case .data: "\(name)Data"
        case .screen: folder
        }
    }

    var layers: [Layer] {
        Layer.allCases.filter { layer in
            switch layer {
            case .domain: domain != nil
            case .data: data != nil
            case .screen: screen != nil
            }
        }
    }

    private func path(_ layer: Layer) -> String {
        switch layer {
        case .domain: "\(folder)/Domain"
        case .data: "\(folder)/Data"
        case .screen: "\(folder)/Presentation"
        }
    }

    var targets: [Target] {
        let ownDomain: [Target.Dependency] = domain == nil ? [] : [.byName(name: module(.domain))]
        return layers.map { layer in
            let dependencies: [Target.Dependency] =
                switch layer {
                case .domain: ["Types"] + (domain ?? [])
                case .data: ["Types", "Networking"] + ownDomain + (data ?? [])
                case .screen: Self.screenBase + ownDomain + (screen ?? [])
                }
            return target(
                .features, module(layer), dependencies, folder: path(layer),
                swiftSettings: layer == .screen ? mainActor : nil)
        }
    }

    var testTargets: [Target] {
        Layer.allCases.compactMap { layer -> Target? in
            guard let extra = testLayers[layer] else { return nil }
            return tests(
                .features, module(layer), ["TestSupport"] + extra,
                folder: path(layer),
                swiftSettings: layer == .screen ? mainActor : nil)
        }
    }
}

let features = [
    // Có màn và có dữ liệu / trạng thái riêng.
    Feature(
        name: "Auth", domain: ["FavouriteDomain"], data: ["Storage"], screen: ["Domain", "FavouriteDomain"],
        testLayers: [.domain: [], .data: [], .screen: []]),
    Feature(
        name: "Favourite", domain: ["Domain"], data: ["Domain", "AppData"], screen: ["Domain", "AuthDomain"],
        testLayers: [.domain: [], .data: [], .screen: []]),
    Feature(
        name: "Credit", domain: [], data: ["Storage"], screen: ["AuthDomain"],
        testLayers: [.domain: [], .data: [], .screen: []]),
    Feature(
        name: "Payment", domain: ["CreditDomain"], data: ["Storage"],
        screen: ["AuthDomain", "CreditDomain", "FlagDomain"], testLayers: [.domain: [], .data: [], .screen: []]),
    Feature(
        name: "Quiz", domain: ["Domain"], data: ["AppData"],
        screen: ["Domain", "AuthDomain", "CreditDomain", "FlagDomain"], testLayers: [.data: [], .screen: []]),
    Feature(
        name: "Chat", domain: ["Domain"], data: ["Domain", "AppData"],
        screen: ["Domain", "AuthDomain", "CreditDomain", "FlagDomain"], testLayers: [.data: [], .screen: []]),
    Feature(
        name: "Appearance", domain: [], data: ["Storage"],
        screen: ["Domain", "AuthDomain", "FlagDomain", "PaymentDomain"], testLayers: [.domain: [], .data: [], .screen: []]),
    Feature(name: "InAppMessage", domain: [], data: ["Storage"], screen: [], testLayers: [.domain: [], .data: []]),
    Feature(name: "Onboarding", domain: ["Storage"], screen: [], testLayers: [.domain: [], .screen: []]),

    // Chỉ có màn.
    Feature(name: "Home", screen: ["Domain"], testLayers: [.screen: []]),
    Feature(name: "Details", screen: ["Domain", "FavouriteDomain"], testLayers: [.screen: []]),
    Feature(name: "Explore", screen: ["AuthDomain", "FlagDomain"], testLayers: [.screen: []]),
    Feature(
        name: "Me",
        screen: ["AnalyticsDomain", "AppearanceDomain", "AuthDomain", "CreditDomain", "FlagDomain", "InAppMessageDomain", "PaymentDomain"],
        testLayers: [.screen: []]),

    // Không có màn.
    Feature(name: "Analytics", domain: [], data: ["Storage"], testLayers: [.domain: [], .data: ["AuthData"]]),
    Feature(name: "Flag", domain: [], data: ["Storage"], testLayers: [.domain: [], .data: ["HeartbeatData"]]),
    Feature(name: "AppUpdate", domain: [], data: [], testLayers: [.domain: [], .data: []]),
    Feature(name: "Heartbeat", domain: [], data: ["Storage"], testLayers: [.domain: [], .data: []]),
]

/// `<X>Domain` của mọi feature có tầng này: `TestSupport` cài fake cho protocol của chúng.
let featureDomains: [Target.Dependency] = features.filter { $0.domain != nil }.map { .byName(name: $0.module(.domain)) }
let allFeatureTargets: [Target.Dependency] = features.flatMap { feature in
    feature.layers.map { .byName(name: feature.module($0)) }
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
        // Như trên với engine Flutter (App target và CollectionHostTests).
        .library(name: "CollectionHost", targets: ["CollectionHost"]),
    ],
    dependencies: [
        // Trang Flutter đã đóng gói (XCFramework + lớp bọc Swift), chép từ pokepoke-crossplatform.
        .package(path: "../PokePokeCollection")
    ],
    targets: [
        target(.core, "Types"),
        target(.core, "Storage"),
        target(.core, "Networking", ["Types"]),

        target(
            nil, "DesignSystem", ["Types", "Localization"], resources: [.process("Resources")],
            swiftSettings: mainActor),
        target(nil, "Localization", ["Types"], resources: [.process("Resources")]),
        target(nil, "Navigation", ["Types", "AnalyticsDomain", "FlagDomain"], swiftSettings: mainActor),
        // Quy ước của server mình (header mọi request, nghĩa của lỗi): chỉ AppShell và TestSupport dùng.
        target(nil, "ServerRules", ["Networking"]),

        target(.business, "Domain", ["Types"]),
        target(.business, "AppData", ["Types", "Storage", "Networking", "Domain"], folder: "Data"),
    ] + features.flatMap(\.targets) + [
        target(
            nil, "AppShell",
            Feature.screenBase + ["Storage", "Networking", "ServerRules", "Domain", "AppData", "EmbeddedShared"] + allFeatureTargets,
            swiftSettings: mainActor),
        // Trang CMP (I25): cầu nối IosHostApi qua HTTPClient. Target duy nhất dùng PokePokeRewards (Frameworks/README.md).
        .binaryTarget(name: "PokePokeRewards", path: "Frameworks/PokePokeRewards.xcframework"),
        // Phần chung của mọi trang nhúng, không link framework nào: AppShell dùng được.
        target(.embedded, "EmbeddedShared", ["Networking"], folder: "Shared", swiftSettings: mainActor),
        target(.embedded, "RewardsHost", ["Types", "Networking", "PokePokeRewards"]),
        // Cầu nối CollectionHostApi và màn giữ engine (I30). Target duy nhất dùng PokePokeCollection.
        target(
            .embedded, "CollectionHost",
            [
                "Types", "Networking", "DesignSystem", "Localization",
                .product(name: "PokePokeCollection", package: "PokePokeCollection"),
            ], swiftSettings: mainActor),
        // Chỉ test target được phụ thuộc: không thuộc nhóm nào.
        target(nil, "TestSupport", ["Types", "Storage", "Domain", "Networking", "ServerRules"] + featureDomains),

        tests(.core, "Types"),
        tests(.core, "Storage", ["TestSupport"]),
        tests(.core, "Networking", ["TestSupport"]),
        tests(nil, "DesignSystem", swiftSettings: mainActor),
        tests(nil, "Localization"),
        tests(nil, "Navigation", swiftSettings: mainActor),
        tests(nil, "ServerRules", ["TestSupport"]),
        tests(.business, "AppData", ["TestSupport"], folder: "DataTests", resources: [.copy("Fixtures")]),
    ] + features.flatMap(\.testTargets) + [
        tests(nil, "AppShell", ["TestSupport"], swiftSettings: mainActor),
        tests(.embedded, "EmbeddedShared", folder: "SharedTests", swiftSettings: mainActor),
        tests(.embedded, "RewardsHost", ["TestSupport"]),
        tests(.embedded, "CollectionHost", ["TestSupport"], swiftSettings: mainActor),
    ]
)
