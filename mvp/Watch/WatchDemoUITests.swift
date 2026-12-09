import XCTest

final class WatchDemoUITests: XCTestCase {
    @MainActor
    func testPairedPhoneSummary() throws {
        guard ProcessInfo.processInfo.environment["STRESSMONITOR_TEST_PAIRED_PHONE"] == "1" else {
            throw XCTSkip("須先啟動已配對的 iPhone 合成資料版")
        }
        let app = XCUIApplication(bundleIdentifier: "com.casperch100.StressMonitor.watchkitapp")
        app.launch()
        XCTAssertTrue(app.staticTexts["合成資料 · 示範"].waitForExistence(timeout: 20))
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["來自 iPhone 的示範"].waitForExistence(timeout: 30))
    }

    @MainActor
    func testTodayAndComparison() {
        let app = XCUIApplication(bundleIdentifier: "com.casperch100.StressMonitor.watchkitapp")
        app.launch()
        XCTAssertTrue(app.staticTexts["合成資料 · 示範"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "HRV")).firstMatch.waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "量測 ")).firstMatch.exists)
        let comparison = app.buttons["比較依據"]
        XCTAssertTrue(comparison.exists)
        comparison.tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "示範參考範圍")).firstMatch.waitForExistence(timeout: 5))
        app.buttons["收起比較依據"].tap()
        XCTAssertTrue(comparison.exists)
    }
}
