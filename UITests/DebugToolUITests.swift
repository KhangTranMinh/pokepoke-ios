import XCTest

/// Con bọ chỉ có ở Dev / QA; UI test chạy Dev Debug.
final class DebugToolUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    func testBugShowsOverOnboardingAndOpensMenu() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding_skip"].waitForExistence(timeout: 10))   // đang có cover
        let bug = app.buttons["debugtool_bug"]
        XCTAssertTrue(bug.waitForExistence(timeout: 5))                                // nằm trên cover
        bug.tap()
        XCTAssertTrue(app.navigationBars["Debug tool"].waitForExistence(timeout: 5))
        app.buttons["debugtool_close"].tap()
        XCTAssertTrue(app.buttons["onboarding_skip"].waitForExistence(timeout: 5))
        app.buttons["onboarding_skip"].tap()                                           // chạm xuyên window con bọ
        XCTAssertTrue(app.navigationBars["Home"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testDragSnapsToLeftEdgeAndIsRemembered() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-AppleLanguages", "(en)"]
        app.launch()
        let bug = app.buttons["debugtool_bug"]
        XCTAssertTrue(bug.waitForExistence(timeout: 10))
        let width = app.windows.firstMatch.frame.width
        XCTAssertGreaterThan(bug.frame.midX, width / 2)                                // mặc định mép phải
        bug.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.4)))
        let snapped = NSPredicate { _, _ in bug.frame.midX < width / 2 && bug.frame.minX < 40 }
        wait(for: [expectation(for: snapped, evaluatedWith: nil)], timeout: 5)

        app.terminate()
        app.launchArguments = ["-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(bug.waitForExistence(timeout: 10))
        XCTAssertLessThan(bug.frame.midX, width / 2)                                   // nhớ vị trí
    }

    @MainActor
    func testDeeplinkTesterOpensTab() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding_skip"].waitForExistence(timeout: 10))
        app.buttons["onboarding_skip"].tap()
        XCTAssertTrue(app.navigationBars["Home"].waitForExistence(timeout: 10))
        app.buttons["debugtool_bug"].tap()
        app.buttons["debugtool_deeplink"].tap()
        let field = app.textFields["debugtool_deeplink_field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        app.buttons["pokepoke-dev://me"].tap()                                         // điền mẫu
        app.buttons["debugtool_deeplink_open"].tap()
        XCTAssertTrue(app.buttons["profile_login"].waitForExistence(timeout: 10))   // tab Me (I11a), chưa đăng nhập
        XCTAssertFalse(app.navigationBars["Debug tool"].exists)
    }
}
