import XCTest

/// Luồng khi chưa đăng nhập, backend giả (như `HomeFlowUITests`).
final class LoggedOutFlowUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    func testTapCardWhileLoggedOutOpensLoginSheet() {
        let app = launch()
        XCTAssertTrue(card(app, 1).appears(timeout: 10))
        card(app, 1).tap()
        XCTAssertTrue(app.buttons["auth_google"].appears(timeout: 5))
        app.buttons["auth_close"].tap()
        XCTAssertTrue(app.buttons["auth_google"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.navigationBars["Home"].exists)
    }

    @MainActor
    func testFavouriteTabWhileLoggedOutShowsLoginPrompt() {
        let app = launch()
        XCTAssertTrue(app.navigationBars["Home"].appears(timeout: 10))
        app.tabBars.buttons["Favourites"].tap()
        XCTAssertTrue(app.buttons["favourite_login"].appears(timeout: 5))
        app.buttons["favourite_login"].tap()
        XCTAssertTrue(app.buttons["auth_google"].appears(timeout: 5))
    }

    @MainActor
    func testMeTabWhileLoggedOutShowsLoginAndEnglishLanguage() {
        let app = launch()
        XCTAssertTrue(app.navigationBars["Home"].appears(timeout: 10))
        app.tabBars.buttons["Me"].tap()
        XCTAssertTrue(app.buttons["profile_login"].appears(timeout: 5))
        XCTAssertTrue(app.buttons["profile_language"].exists)
        XCTAssertTrue(app.staticTexts["English"].exists)
    }

    /// navigation.md §7 (I12): mở URL deeplink khi đã qua onboarding, chưa đăng nhập → sheet Login; đóng → vẫn ở Home.
    /// Mở bằng `XCUIDevice.shared.system.open` (qua SpringBoard, app giữ nguyên trạng thái) → hộp thoại "Open in …" → Open.
    /// (`XCUIApplication.open` chạy lại app với launch argument `-uitest-reset` nên mất trạng thái.)
    @MainActor
    func testDeeplinkToPokemonWhileLoggedOutOpensLoginSheet() {
        let app = launch()
        XCTAssertTrue(app.navigationBars["Home"].appears(timeout: 10))
        XCUIDevice.shared.system.open(URL(string: "pokepoke-dev://pokemon/25")!)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let open = springboard.buttons["Open"]
        if open.appears(timeout: 10) { open.tap() }
        XCTAssertTrue(app.buttons["auth_google"].appears(timeout: 10))
        app.buttons["auth_close"].tap()
        XCTAssertTrue(app.buttons["auth_google"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.navigationBars["Home"].exists)
    }
}
