import XCTest

final class WatchDemoUITests: XCTestCase {
    private let bundleID = "com.casperch100.StressMonitor.watchkitapp"

    /// Requires an installed iPhone synthetic Debug build that `verification/watch_paired_ui_test.sh`
    /// relaunches when this test prints its marks.
    @MainActor
    func testPairedPhoneSummary() throws {
        let since = try pairedRunStart()
        let app = launchForPairedRun()
        mark("local-ready")
        // Only a summary the iPhone calculated during this run counts; a restored context is older.
        try waitForPhoneSummary(in: app, since: since)
        XCTAssertFalse(app.staticTexts["這是一陣子前的量測"].exists)
    }

    /// P3-7. The iPhone leaves the synthetic demo; the Watch drops the iPhone summary and keeps it
    /// dropped after a relaunch, when the system restores the latest application context.
    @MainActor
    func testPairedPhoneRetraction() throws {
        let since = try pairedRunStart()
        let app = launchForPairedRun()
        mark("local-ready")
        try waitForPhoneSummary(in: app, since: since)
        mark("phone-shown")

        XCTAssertTrue(waitUntil(90) { self.phoneSources(in: app).isEmpty && self.localSource(in: app).exists },
                      "iPhone 離開示範資料後，Watch 仍顯示 iPhone 摘要")

        app.terminate()
        app.launch()
        XCTAssertTrue(anySource(in: app).waitForExistence(timeout: 20), "第一屏沒有來源標示")
        XCTAssertTrue(localSource(in: app).waitForExistence(timeout: 20), "重新開啟後沒有顯示手錶本機示範")
        XCTAssertFalse(waitUntil(5) { !self.phoneSources(in: app).isEmpty }, "重新開啟後又出現已撤回的 iPhone 摘要")
        XCTAssertTrue(localSource(in: app).label.hasPrefix("合成資料 · 手錶本機示範"))
    }

    @MainActor
    func testTodayAndComparison() {
        let app = XCUIApplication(bundleIdentifier: bundleID)
        app.launchArguments = ["-watchDemoLocalOnly"]
        app.launch()
        XCTAssertTrue(anySource(in: app).waitForExistence(timeout: 20), "第一屏沒有來源標示")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "HRV")).firstMatch.waitForExistence(timeout: 20))
        // BR-16. The source and calculation time are on the first screen, before any scrolling.
        let local = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "watchDemo.source.local.")).firstMatch
        XCTAssertTrue(local.waitForExistence(timeout: 5), "未隔離至手錶本機示範")
        XCTAssertTrue(local.label.hasPrefix("合成資料 · 手錶本機示範 · "), "來源行應含合成標示、來源與計算時間：\(local.label)")
        XCTAssertTrue(local.isHittable, "來源標籤不在第一屏")
        XCTAssertTrue(app.otherElements.matching(NSPredicate(format: "label CONTAINS %@", "平常範圍")).firstMatch.exists ||
                      app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "平常範圍")).firstMatch.exists,
                      "範圍儀表的文字等價不存在")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "量測 ")).firstMatch.exists)
        XCTAssertFalse(app.staticTexts["這是一陣子前的量測"].exists)
        // RQ-039. The synthetic heart rate sits with its own time; nothing judges it.
        let heartRate = app.staticTexts["watchDemo.heartRate"]
        XCTAssertTrue(heartRate.waitForExistence(timeout: 5), "Watch 沒有顯示合成心率")
        XCTAssertTrue(heartRate.label.hasPrefix("心率 68 下／分 · "), heartRate.label)
        // BR-20. The local synthetic demo shows today's count so far, as plain digits, without a goal.
        let steps = app.staticTexts["watchDemo.steps"]
        XCTAssertTrue(steps.waitForExistence(timeout: 5), "Watch 沒有顯示合成步數")
        XCTAssertTrue(steps.label.hasPrefix("步數 "), steps.label)
        XCTAssertFalse(steps.label.contains("目標") || steps.label.contains("%"))
        let comparison = app.buttons["比較依據"]
        XCTAssertTrue(comparison.exists)
        comparison.tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "示範參考範圍")).firstMatch.waitForExistence(timeout: 5))
        app.buttons["收起比較依據"].tap()
        XCTAssertTrue(comparison.waitForExistence(timeout: 5))
    }

    /// ADR-011, BR-24. Without an iPhone summary and without the test-only local demo, the Watch
    /// shows no numbers and asks the person to open the iPhone app.
    @MainActor
    func testNoSummaryAsksToOpenIPhone() {
        let app = XCUIApplication(bundleIdentifier: bundleID)
        app.launchArguments = ["-watchIgnoreCompanion"]
        app.launch()
        XCTAssertTrue(app.staticTexts["請在 iPhone 開啟 StressMonitor"].waitForExistence(timeout: 20), "沒有提示到 iPhone 開啟")
        XCTAssertFalse(anySource(in: app).exists, "沒有摘要時不應顯示來源與數字")
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "HRV")).firstMatch.exists)
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "示範")).firstMatch.exists, "不應出現示範")
    }

    // MARK: - Paired run helpers

    private func pairedRunStart() throws -> Int {
        let environment = ProcessInfo.processInfo.environment
        guard environment["STRESSMONITOR_TEST_PAIRED_PHONE"] == "1" else {
            throw XCTSkip("須以 verification/watch_paired_ui_test.sh 執行，由腳本依測試標記重新啟動 iPhone")
        }
        return environment["STRESSMONITOR_TEST_PHONE_SINCE"].flatMap(Int.init) ?? Int(Date().timeIntervalSince1970)
    }

    @MainActor
    private func launchForPairedRun() -> XCUIApplication {
        let app = XCUIApplication(bundleIdentifier: bundleID)
        // ADR-012. The local synthetic demo is Debug-only and must be asked for.
        app.launchArguments = ["-watchDemoLocal"]
        app.launch()
        XCTAssertTrue(anySource(in: app).waitForExistence(timeout: 20), "第一屏沒有來源標示")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "HRV")).firstMatch.waitForExistence(timeout: 20))
        return app
    }

    /// The paired script waits for these lines in the test log before it relaunches the iPhone.
    private func mark(_ name: String) {
        print("STRESSMONITOR_MARK \(name)")
    }

    @MainActor
    private func phoneSources(in app: XCUIApplication) -> [Int] {
        app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "watchDemo.source.phone."))
            .allElementsBoundByIndex
            .compactMap { Int($0.identifier.split(separator: ".").last ?? "") }
    }

    @MainActor
    private func anySource(in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "watchDemo.source.")).firstMatch
    }

    @MainActor
    private func localSource(in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "watchDemo.source.local.")).firstMatch
    }

    @MainActor
    private func waitForPhoneSummary(in app: XCUIApplication, since: Int) throws {
        var latest: Int?
        _ = waitUntil(90) {
            latest = self.phoneSources(in: app).max()
            return (latest ?? .min) >= since
        }
        let calculated = try XCTUnwrap(latest, "Watch 沒有顯示 iPhone 摘要")
        XCTAssertGreaterThanOrEqual(calculated, since, "顯示的是本輪之前的 iPhone 摘要")
    }

    @MainActor
    private func waitUntil(_ seconds: TimeInterval, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        repeat {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(1))
        } while Date() < deadline
        return condition()
    }
}
