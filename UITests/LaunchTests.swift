// UITests/LaunchTests.swift
import XCTest

final class LaunchTests: XCTestCase {
    @MainActor
    func testLaunchShowsDevEnvironment() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["env_name"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["env_name"].label, "dev")
        XCTAssertEqual(app.staticTexts["base_url"].label, "https://pokepoke-dev.duckdns.org/")
    }
}
