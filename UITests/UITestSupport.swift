import XCTest

extension XCUIElement {
    /// Như `waitForExistence` nhưng kiểm ngay trước: `waitForExistence` luôn đợi khoảng 1 giây rồi mới kiểm lần đầu,
    /// cộng lại là hàng chục giây mỗi lần chạy. UI test dùng hàm này; chờ biến mất thì dùng `waitForNonExistence`.
    @MainActor
    func appears(timeout: TimeInterval) -> Bool {
        exists || waitForExistence(timeout: timeout)
    }
}

extension XCTestCase {
    /// Mở app sạch (onboarding hiện lại), backend giả; `skipOnboarding` → bấm Skip, chờ màn Home.
    @MainActor
    func launch(language: String = "en", skipOnboarding: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-uitest-stub-network", "-AppleLanguages", "(\(language))"]
        app.launch()
        if skipOnboarding {
            XCTAssertTrue(app.buttons["onboarding_skip"].appears(timeout: 10))
            app.buttons["onboarding_skip"].tap()
        }
        return app
    }

    @MainActor
    func card(_ app: XCUIApplication, _ id: Int) -> XCUIElement {
        app.descendants(matching: .any)["pokemon_card_\(id)"].firstMatch
    }
}
