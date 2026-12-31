import XCTest

/// Cổng phiên bản (docs backend) với backend giả.
final class AppUpdateUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    private func launch(_ argument: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-uitest-stub-network", argument, "-AppleLanguages", "(en)"]
        app.launch()
        return app
    }

    @MainActor
    func testRequiredUpdateBlocksTheApp() {
        let app = launch("-uitest-update-required")
        XCTAssertTrue(app.buttons["update_required_button"].appears(timeout: 10))
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        XCTAssertFalse(app.buttons["onboarding_skip"].exists)
    }

    @MainActor
    func testAvailableUpdateBannerCanBeDismissed() {
        let app = launch("-uitest-update-available")
        XCTAssertTrue(app.buttons["onboarding_skip"].appears(timeout: 10))
        app.buttons["onboarding_skip"].tap()
        let dismiss = app.buttons["update_banner_dismiss"]
        XCTAssertTrue(dismiss.appears(timeout: 10))
        dismiss.tap()
        XCTAssertTrue(dismiss.waitForNonExistence(timeout: 5))
    }
}
