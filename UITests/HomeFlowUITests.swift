import XCTest

/// Luồng chính với backend giả (`-uitest-stub-network`, App/UITestNetworkStub.swift): không cần mạng.
final class HomeFlowUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    /// Mở app sạch (onboarding hiện lại), backend giả; `skipOnboarding` → bấm Skip, chờ màn Home.
    @MainActor
    private func launch(language: String = "en", skipOnboarding: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-uitest-stub-network", "-AppleLanguages", "(\(language))"]
        app.launch()
        if skipOnboarding {
            XCTAssertTrue(app.buttons["onboarding_skip"].waitForExistence(timeout: 10))
            app.buttons["onboarding_skip"].tap()
        }
        return app
    }

    @MainActor
    private func card(_ app: XCUIApplication, _ id: Int) -> XCUIElement {
        app.descendants(matching: .any)["pokemon_card_\(id)"].firstMatch
    }

    @MainActor
    func testOnboardingNextThroughPagesShowsGrid() {
        let app = launch(skipOnboarding: false)
        let next = app.buttons["onboarding_next"]
        XCTAssertTrue(next.waitForExistence(timeout: 10))
        next.tap()                                   // trang 2
        next.tap()                                   // trang 3 (nút thành "Get started")
        next.tap()                                   // xong
        XCTAssertTrue(app.navigationBars["Home"].waitForExistence(timeout: 10))
        XCTAssertTrue(card(app, 1).waitForExistence(timeout: 10))
    }

    @MainActor
    func testScrollLoadsNextPage() {
        let app = launch()
        XCTAssertTrue(card(app, 1).waitForExistence(timeout: 10))
        XCTAssertFalse(card(app, 21).exists)
        for _ in 0..<10 where !card(app, 21).exists { app.swipeUp() }
        XCTAssertTrue(card(app, 21).waitForExistence(timeout: 5))
    }

    @MainActor
    func testSearchWithTypoFindsPikachuAndClearingRestoresList() {
        let app = launch()
        XCTAssertTrue(card(app, 1).waitForExistence(timeout: 10))
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("pikahcu\n")                  // "\n" = bấm Search trên bàn phím
        XCTAssertTrue(card(app, 25).waitForExistence(timeout: 10))
        XCTAssertFalse(card(app, 1).exists)
        field.tap()                                  // xóa hết chữ → quay lại list
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: "pikahcu".count))
        XCTAssertTrue(card(app, 1).waitForExistence(timeout: 10))
    }

    @MainActor
    func testSearchWithoutResultShowsNotFound() {
        let app = launch()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("zzzz\n")
        XCTAssertTrue(app.staticTexts["No Pokémon named \"zzzz\""].waitForExistence(timeout: 10))
    }

    @MainActor
    func testTapCardWhileLoggedOutOpensLoginSheet() {
        let app = launch()
        XCTAssertTrue(card(app, 1).waitForExistence(timeout: 10))
        card(app, 1).tap()
        XCTAssertTrue(app.buttons["auth_google"].waitForExistence(timeout: 5))
        app.buttons["auth_close"].tap()
        XCTAssertFalse(app.buttons["auth_google"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.navigationBars["Home"].exists)
    }

    @MainActor
    func testFavouriteTabWhileLoggedOutShowsLoginPrompt() {
        let app = launch()
        XCTAssertTrue(app.navigationBars["Home"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Favourites"].tap()
        XCTAssertTrue(app.buttons["favourite_login"].waitForExistence(timeout: 5))
        app.buttons["favourite_login"].tap()
        XCTAssertTrue(app.buttons["auth_google"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testVietnameseTitle() {
        let app = launch(language: "vi")
        XCTAssertTrue(app.navigationBars["Trang chủ"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testMeTabWhileLoggedOutShowsLoginAndEnglishLanguage() {
        let app = launch()
        XCTAssertTrue(app.navigationBars["Home"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Me"].tap()
        XCTAssertTrue(app.buttons["profile_login"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["profile_language"].exists)
        XCTAssertTrue(app.staticTexts["English"].exists)
    }

    /// navigation.md §7 (I12): mở URL deeplink khi đã qua onboarding, chưa đăng nhập → sheet Login; đóng → vẫn ở Home.
    /// Mở bằng `XCUIDevice.shared.system.open` (qua SpringBoard, app giữ nguyên trạng thái) → hộp thoại "Open in …" → Open.
    /// (`XCUIApplication.open` chạy lại app với launch argument `-uitest-reset` nên mất trạng thái.)
    @MainActor
    func testDeeplinkToPokemonWhileLoggedOutOpensLoginSheet() {
        let app = launch()
        XCTAssertTrue(app.navigationBars["Home"].waitForExistence(timeout: 10))
        XCUIDevice.shared.system.open(URL(string: "pokepoke-dev://pokemon/25")!)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let open = springboard.buttons["Open"]
        if open.waitForExistence(timeout: 10) { open.tap() }
        XCTAssertTrue(app.buttons["auth_google"].waitForExistence(timeout: 10))
        app.buttons["auth_close"].tap()
        XCTAssertFalse(app.buttons["auth_google"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.navigationBars["Home"].exists)
    }
}
