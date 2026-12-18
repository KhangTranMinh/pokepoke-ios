import XCTest

final class OnboardingUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    func testOnboardingOnlyOnFirstLaunch() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding_skip"].waitForExistence(timeout: 10))
        app.buttons["onboarding_skip"].tap()
        XCTAssertTrue(app.navigationBars["Home"].waitForExistence(timeout: 10))

        app.terminate()
        app.launchArguments = ["-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Home"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["onboarding_skip"].exists)
    }
}
