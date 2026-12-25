import XCTest

/// Luồng chính với backend giả (`-uitest-stub-network`, App/UITestNetworkStub.swift): không cần mạng.
final class HomeFlowUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    func testOnboardingNextThroughPagesShowsGrid() {
        let app = launch(skipOnboarding: false)
        let next = app.buttons["onboarding_next"]
        XCTAssertTrue(next.appears(timeout: 10))
        next.tap()  // trang 2
        next.tap()  // trang 3 (nút thành "Get started")
        next.tap()  // xong
        XCTAssertTrue(app.navigationBars["Home"].appears(timeout: 10))
        XCTAssertTrue(card(app, 1).appears(timeout: 10))
    }

    @MainActor
    func testScrollLoadsNextPage() {
        let app = launch()
        XCTAssertTrue(card(app, 1).appears(timeout: 10))
        XCTAssertFalse(card(app, 21).exists)
        for _ in 0..<10 where !card(app, 21).exists { app.swipeUp() }
        XCTAssertTrue(card(app, 21).appears(timeout: 5))
    }

    @MainActor
    func testSearchWithTypoFindsPikachuAndClearingRestoresList() {
        let app = launch()
        XCTAssertTrue(card(app, 1).appears(timeout: 10))
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.appears(timeout: 5))
        field.tap()
        field.typeText("pikahcu\n")  // "\n" = bấm Search trên bàn phím
        XCTAssertTrue(card(app, 25).appears(timeout: 10))
        XCTAssertFalse(card(app, 1).exists)
        field.tap()  // xóa hết chữ → quay lại list
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: "pikahcu".count))
        XCTAssertTrue(card(app, 1).appears(timeout: 10))
    }

    @MainActor
    func testSearchWithoutResultShowsNotFound() {
        let app = launch()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.appears(timeout: 10))
        field.tap()
        field.typeText("zzzz\n")
        XCTAssertTrue(app.staticTexts["No Pokémon named \"zzzz\""].appears(timeout: 10))
    }

    @MainActor
    func testVietnameseTitle() {
        let app = launch(language: "vi")
        XCTAssertTrue(app.navigationBars["Trang chủ"].appears(timeout: 10))
    }
}
