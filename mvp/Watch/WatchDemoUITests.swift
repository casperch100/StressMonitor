import XCTest

final class WatchDemoUITests: XCTestCase {
    private let bundleID = "com.casperch100.StressMonitor.watchkitapp"

    /// Requires an installed iPhone synthetic build that is (re)launched after this test starts.
    /// `verification/watch_paired_ui_test.sh` performs that order.
    @MainActor
    func testPairedPhoneSummary() throws {
        let environment = ProcessInfo.processInfo.environment
        guard environment["STRESSMONITOR_TEST_PAIRED_PHONE"] == "1" else {
            throw XCTSkip("須以 verification/watch_paired_ui_test.sh 執行，並在測試期間重新啟動 iPhone 合成資料版")
        }
        // Only a summary the iPhone calculated during this run counts; a restored context is older.
        let since = environment["STRESSMONITOR_TEST_PHONE_SINCE"].flatMap(Int.init)
            ?? Int(Date().timeIntervalSince1970)
        let app = XCUIApplication(bundleIdentifier: bundleID)
        app.launch()
        XCTAssertTrue(app.staticTexts["合成資料 · 示範"].waitForExistence(timeout: 20))
        app.swipeUp()

        let phone = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "watchDemo.source.phone."))
        let deadline = Date().addingTimeInterval(90)
        var latest: Int?
        while Date() < deadline {
            latest = phone.allElementsBoundByIndex
                .compactMap { Int($0.identifier.split(separator: ".").last ?? "") }
                .max()
            if let latest, latest >= since { break }
            RunLoop.current.run(until: Date().addingTimeInterval(1))
        }
        let calculated = try XCTUnwrap(latest, "Watch 沒有顯示 iPhone 摘要")
        XCTAssertGreaterThanOrEqual(calculated, since, "顯示的是本輪之前的 iPhone 摘要")
        XCTAssertFalse(app.staticTexts["上一筆量測已有一段時間"].exists)
    }

    @MainActor
    func testTodayAndComparison() {
        let app = XCUIApplication(bundleIdentifier: bundleID)
        app.launchArguments = ["-watchDemoLocalOnly"]
        app.launch()
        XCTAssertTrue(app.staticTexts["合成資料 · 示範"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "HRV")).firstMatch.waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "量測 ")).firstMatch.exists)
        XCTAssertFalse(app.staticTexts["上一筆量測已有一段時間"].exists)
        let comparison = app.buttons["比較依據"]
        XCTAssertTrue(comparison.exists)
        comparison.tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "示範參考範圍")).firstMatch.waitForExistence(timeout: 5))
        app.buttons["收起比較依據"].tap()
        XCTAssertTrue(comparison.waitForExistence(timeout: 5))
        app.swipeUp()
        let local = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "watchDemo.source.local.")).firstMatch
        XCTAssertTrue(local.waitForExistence(timeout: 5), "未隔離至手錶本機示範")
        XCTAssertEqual(local.label, "手錶本機示範")
    }
}
