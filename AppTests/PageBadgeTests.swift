import Testing

@testable import PokePoke

/// Test chạy ở Dev Debug; Prod không định nghĩa `DEBUGTOOL` nên là false (configs/Prod.xcconfig).
@Test("Dev builds show the tester badge on the cross-platform pages")
@MainActor func pageBadgeInDev() {
    #expect(PageBadge.isShown)
}
