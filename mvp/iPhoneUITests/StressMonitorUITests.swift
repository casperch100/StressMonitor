import XCTest

/// iPhone UI checks for the range gauge, trends and the value-only signals.
/// Every launch starts from an empty synthetic store (`-uiTestResetDemo`); no health data is used.
final class StressMonitorUITests: XCTestCase {
    /// BR-19, BR-20, BR-21. Words that would turn a value into a judgement, a goal or a score.
    private let judgement = ["正常", "偏低", "偏高", "異常", "警示", "風險", "缺氧", "目標", "達成", "分數", "0–100", "即時"]

    override func setUp() {
        continueAfterFailure = false
    }

    // MARK: - TC-010-G, TC-036, TC-037, TC-038

    /// Today shows the status, the gauge's text equivalent and the HRV value, and the background
    /// signals as value, unit and time only. No score or judgement wording anywhere on the page.
    @MainActor
    func testTodayShowsGaugeAndValueOnlySignals() throws {
        let app = launch()
        XCTAssertTrue(app.staticTexts["跟你平常差不多"].waitForExistence(timeout: 20), "沒有狀態文字")
        XCTAssertTrue(element(app, labelContaining: "平常範圍").waitForExistence(timeout: 5), "範圍儀表沒有文字等價")
        XCTAssertTrue(app.staticTexts["毫秒"].exists, "沒有 HRV 毫秒值")
        // TC-042, ADR-014. Two numbers first, and today's 0–24 h chart.
        XCTAssertTrue(element(app, id: "todayValueHeadline").label.contains("毫秒"))
        let heart = element(app, id: "todayHeartHeadline")
        XCTAssertTrue(heart.exists && heart.label.contains("下／分"), heart.label)
        let chart = element(app, id: "todayChart")
        XCTAssertTrue(chart.exists, "沒有今天 0–24 時圖")
        XCTAssertTrue(chart.label.contains("心率介於") && chart.label.contains("HRV 共"), chart.label)

        let steps = element(app, id: "todaySteps")
        let breathing = element(app, id: "todayRespiration")
        let oxygen = element(app, id: "todayOxygen")
        XCTAssertTrue(steps.waitForExistence(timeout: 5))
        XCTAssertTrue(steps.label.contains("步") && steps.label.contains("截至"), steps.label)
        XCTAssertTrue(breathing.label.contains("次／分"), breathing.label)
        XCTAssertTrue(oxygen.label.contains("%"), oxygen.label)
        // TC-041, BR-26. Last night's sleep: a duration and a span, in the bottom-right slot.
        let sleep = element(app, id: "todaySleep")
        XCTAssertTrue(sleep.exists, "沒有昨晚睡眠")
        XCTAssertTrue(sleep.label.contains("昨晚睡眠") && sleep.label.contains("6 小時 30 分") && sleep.label.contains("23:50 – 06:30"), sleep.label)
        XCTAssertTrue(sleep.frame.minX > steps.frame.maxX, "睡眠應在今日步數右邊")

        assertNoJudgement(app)
        // BR-11 (M11). The shown measurement is "這筆", never "這次".
        XCTAssertFalse(element(app, labelContaining: "這次").exists, "今日頁不應出現「這次」")
        attachScreenshot(app, "today-typical")
    }

    /// Missing data is named, never shown as 0, and the gauge is hidden.
    @MainActor
    func testMissingScenarioIsNeutral() throws {
        let app = launch(["-uiTestScenario", "missing"])
        let steps = element(app, id: "todaySteps")
        XCTAssertTrue(steps.waitForExistence(timeout: 20))
        XCTAssertTrue(steps.label.contains("暫無資料"), steps.label)
        XCTAssertTrue(element(app, id: "todayRespiration").label.contains("暫無資料"))
        XCTAssertTrue(element(app, id: "todayOxygen").label.contains("暫無資料"))
        XCTAssertTrue(element(app, id: "todaySleep").label.contains("暫無資料"), "缺資料時睡眠應為暫無資料")
        XCTAssertFalse(element(app, labelContaining: "0 步").exists, "缺失不可顯示為 0")
        XCTAssertFalse(element(app, labelContaining: "平常範圍").exists, "沒有資料時不應顯示儀表")
        assertNoJudgement(app)
        attachScreenshot(app, "today-missing")
    }

    /// BR-15, BR-20, BR-21. A pause hides steps, respiration, oxygen and the gauge.
    @MainActor
    func testPauseHidesBackgroundSignals() throws {
        let app = launch()
        XCTAssertTrue(app.staticTexts["跟你平常差不多"].waitForExistence(timeout: 20))
        tab(app, "設定").tap()
        // Settings is a lazy list: the pause button only exists once it is scrolled into view.
        XCTAssertTrue(app.staticTexts["資料來源"].waitForExistence(timeout: 10) || app.buttons["重新整理"].waitForExistence(timeout: 5))
        let pause = app.buttons["暫停匯入"]
        scrollUntilHittable(app, pause)
        XCTAssertTrue(pause.isHittable, "找不到「暫停匯入」")
        pause.tap()
        tab(app, "今日").tap()
        XCTAssertTrue(app.staticTexts["讀取先暫停了"].waitForExistence(timeout: 10), "沒有暫停狀態")
        XCTAssertFalse(element(app, id: "todaySteps").exists)
        XCTAssertFalse(element(app, id: "todayRespiration").exists)
        XCTAssertFalse(element(app, id: "todayOxygen").exists)
        XCTAssertFalse(element(app, id: "todaySleep").exists, "暫停時不應顯示睡眠")
        XCTAssertFalse(element(app, labelContaining: "平常範圍").exists)
        attachScreenshot(app, "today-paused")
    }

    // MARK: - TC-012-T

    /// Trends explain the points and the band. That points are never joined is checked by the attached screenshot.
    @MainActor
    func testTrendsExplainPointsAndBand() throws {
        let app = launch()
        XCTAssertTrue(app.staticTexts["跟你平常差不多"].waitForExistence(timeout: 20))
        tab(app, "趨勢").tap()
        XCTAssertTrue(app.staticTexts["近 7 天"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["每個點是一筆量測，淡色帶是你平常的範圍。"].exists, "缺少點與範圍帶的說明")
        XCTAssertTrue(app.staticTexts["今日資料仍可能更新。"].exists, "缺少今天未結束的說明")
        // 2026-12-13 (owner). Trends keeps only the 7-day chart; the record list is gone.
        XCTAssertFalse(app.staticTexts["量測紀錄"].exists, "趨勢頁不應再列出量測紀錄")
        XCTAssertFalse(app.buttons["查看量測細節"].exists, "趨勢頁不應再有量測細節")
        assertNoJudgement(app)
        XCTAssertFalse(element(app, labelContaining: "這次").exists, "趨勢頁不應出現「這次」")
        attachScreenshot(app, "trends")
    }

    // MARK: - TC-011-R

    /// M3. Entering Apple Health mode reads at once, and Today says when it last read successfully or that it has not.
    /// The simulator has no HealthKit permission or samples, so the read itself fails and "尚未成功讀取" is correct.
    /// That a read happened is shown in Settings: every type leaves "尚未查詢" after the query.
    @MainActor
    func testAppleHealthModeReadsAndShowsLastRead() throws {
        let app = launch(["-uiTestAppleHealthMode", "-uiTestResetAppleHealthStore"])
        let source = element(app, id: "sourceLine")
        XCTAssertTrue(source.waitForExistence(timeout: 20))
        XCTAssertTrue(source.label.hasPrefix("資料來源：Apple 健康 · "), source.label)
        XCTAssertTrue(source.label.contains("上次成功讀取") || source.label.contains("尚未成功讀取"), source.label)
        // BR-23 (ADR-012). With no data the person can grant read access from Today; there is no demo mode.
        XCTAssertTrue(app.buttons["允許讀取 Apple 健康"].waitForExistence(timeout: 10), "今日頁沒有允許讀取的入口")
        tab(app, "設定").tap()
        XCTAssertFalse(app.buttons["切換至示範資料"].exists, "不應有示範資料切換")
        XCTAssertFalse(element(app, labelContaining: "示範資料").exists, "Apple 健康模式不應提到示範資料")
        let queried = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@ OR label CONTAINS %@ OR label CONTAINS %@",
                                  "查詢暫時未完成", "目前沒有可讀資料", "已讀到資料")).firstMatch
        XCTAssertTrue(queried.waitForExistence(timeout: 20), "進入 Apple 健康模式後沒有讀取（仍為「尚未查詢」）")
        attachScreenshot(app, "settings-apple-health")
    }

    // MARK: - TC-019-G

    /// The largest accessibility text size keeps Today readable and its controls reachable.
    @MainActor
    func testLargestTextSizeKeepsTodayReachable() throws {
        let app = launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        XCTAssertTrue(app.staticTexts["跟你平常差不多"].waitForExistence(timeout: 20))
        XCTAssertTrue(element(app, labelContaining: "平常範圍").exists)
        let weekly = app.buttons["查看近 7 天"]
        XCTAssertTrue(weekly.waitForExistence(timeout: 5))
        scrollUntilHittable(app, weekly)
        XCTAssertTrue(weekly.isHittable, "最大字級時無法到達「查看近 7 天」")
        weekly.tap()
        XCTAssertTrue(app.staticTexts["近 7 天"].waitForExistence(timeout: 10), "最大字級時無法進入趨勢")
        attachScreenshot(app, "trends-largest-text")
    }

    // MARK: - Helpers

    // MARK: - TC-040

    /// RQ-040, BR-22. An info button opens a topic of the reading guide: what it is, how to read it,
    /// what can affect it and the shared reminder, without judgement words. The general link lists every topic.
    @MainActor
    func testReadingGuideOpensAndCloses() throws {
        let app = launch()
        XCTAssertTrue(app.staticTexts["跟你平常差不多"].waitForExistence(timeout: 20))
        let info = element(app, id: "guide.hrv")
        XCTAssertTrue(info.waitForExistence(timeout: 5), "HRV 旁沒有說明按鈕")
        info.tap()
        XCTAssertTrue(app.staticTexts["這是什麼"].waitForExistence(timeout: 5), "說明卡片沒有打開")
        XCTAssertTrue(app.staticTexts["怎麼看"].exists)
        XCTAssertTrue(app.staticTexts["可能影響它的事"].exists)
        XCTAssertTrue(element(app, labelContaining: "不一定比較好").exists, "HRV 說明缺少「比較高不一定比較好」")
        XCTAssertTrue(element(app, labelContaining: "不是醫療檢測").exists, "缺少共同提醒")
        for word in ["正常", "異常", "偏低", "偏高", "分數"] {
            XCTAssertFalse(element(app, labelContaining: word).exists, "說明不應出現「\(word)」")
        }
        attachScreenshot(app, "guide-hrv")
        app.buttons["完成"].tap()
        XCTAssertFalse(app.staticTexts["可能影響它的事"].waitForExistence(timeout: 2), "說明卡片沒有關閉")

        let all = element(app, id: "guideLink.all")
        scrollUntilHittable(app, all)
        all.tap()
        XCTAssertTrue(app.navigationBars["怎麼讀這些數字"].waitForExistence(timeout: 5), "沒有完整說明")
        attachScreenshot(app, "guide-all")
        app.buttons["完成"].tap()
    }

    // MARK: - TC-010-V

    /// AC-010 (2026-12-13). Measured but not comparable: the number leads, "not compared" is a quiet line.
    @MainActor
    func testNotComparableLeadsWithTheNumber() throws {
        let app = launch(["-uiTestScenario", "active"])
        let value = element(app, id: "todayValueHeadline")
        XCTAssertTrue(value.waitForExistence(timeout: 20), "沒有以數值為主的大字")
        XCTAssertTrue(value.label.contains("43") && value.label.contains("毫秒"), value.label)
        XCTAssertTrue(element(app, labelContaining: "還不跟你的平常比較").exists, "缺少小字說明")
        XCTAssertFalse(app.staticTexts["這筆先不拿來比較"].exists, "不應再用「不比較」當大標題")
        attachScreenshot(app, "today-value-first")
    }

    // MARK: - TC-025

    /// RQ-025, BR-25 (revised 2026-12-13). One tap saves with feedback; tags and a new number edit the same entry;
    /// 完成 folds the card and hides 1–5 for the cooldown; 修改 reopens it; the trend chart shows it; it can be deleted.
    @MainActor
    func testFeelingIsSavedTaggedAndShownOnTrends() throws {
        let app = launch()
        XCTAssertTrue(app.staticTexts["跟你平常差不多"].waitForExistence(timeout: 20))
        // 2026-12-13. The card stays folded until asked for.
        XCTAssertFalse(app.buttons["feeling.level.4"].exists, "1–5 不應一直出現")
        let open = app.buttons["feeling.open"]
        scrollUntilHittable(app, open)
        XCTAssertTrue(open.isHittable, "看不到「記錄現在的感受」")
        open.tap()
        let four = app.buttons["feeling.level.4"]
        XCTAssertTrue(four.waitForExistence(timeout: 5), "點了沒有展開")
        scrollUntilHittable(app, four)
        XCTAssertTrue(app.staticTexts["1 很輕鬆"].exists && app.staticTexts["5 壓力很大"].exists, "缺少兩端的文字")
        four.tap()
        let saved = element(app, id: "feeling.saved")
        XCTAssertTrue(saved.waitForExistence(timeout: 5), "點了數字沒有儲存")
        XCTAssertTrue(saved.label.contains("感受 4"), saved.label)
        let meeting = app.buttons["feeling.tag.meeting"]
        scrollUntilHittable(app, meeting)
        meeting.tap()
        XCTAssertTrue(waitUntil(5) { meeting.isSelected }, "標籤沒有被選取")
        let two = app.buttons["feeling.level.2"]
        scrollUntilHittable(app, two)
        two.tap()
        XCTAssertTrue(waitUntil(5) { self.element(app, id: "feeling.saved").label.contains("感受 2") }, "改數字沒有改到同一筆")
        assertNoJudgement(app)
        attachScreenshot(app, "feeling-editor")

        let done = app.buttons["feeling.done"]
        scrollUntilHittable(app, done)
        done.tap()
        let folded = element(app, id: "feeling.collapsed")
        XCTAssertTrue(folded.waitForExistence(timeout: 5), "按完成後沒有收起")
        XCTAssertTrue(folded.label.contains("記下了 2") && folded.label.contains("開會"), folded.label)
        XCTAssertFalse(app.buttons["feeling.level.3"].exists, "冷卻期間不應出現 1–5")
        XCTAssertTrue(app.staticTexts["3 分鐘後可以再記一筆。"].exists)
        attachScreenshot(app, "feeling-folded")

        tab(app, "趨勢").tap()
        let lane = element(app, id: "feelingLane")
        XCTAssertTrue(lane.waitForExistence(timeout: 10), "趨勢頁沒有感受時間軸")
        XCTAssertTrue(lane.label.contains("感受 2"), lane.label)
        XCTAssertFalse(lane.label.contains("感受 4"), "修改不應新增一筆")
        attachScreenshot(app, "trends-feeling")

        tab(app, "今日").tap()
        let edit = app.buttons["feeling.edit"]
        scrollUntilHittable(app, edit)
        edit.tap()
        XCTAssertTrue(element(app, id: "feeling.saved").waitForExistence(timeout: 5), "修改沒有打開")
        let delete = app.buttons["刪除這筆"]
        scrollUntilHittable(app, delete)
        delete.tap()
        XCTAssertTrue(app.buttons["feeling.open"].waitForExistence(timeout: 5), "刪除後應回到收起的一行")
        XCTAssertFalse(element(app, id: "feeling.collapsed").exists)
        tab(app, "趨勢").tap()
        XCTAssertFalse(element(app, id: "feelingLane").waitForExistence(timeout: 3), "刪除後趨勢頁仍有感受")
    }

    @MainActor
    private func waitUntil(_ seconds: TimeInterval, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        return condition()
    }

    @MainActor
    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestResetDemo"] + extra
        app.launch()
        return app
    }

    @MainActor
    private func element(_ app: XCUIApplication, id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @MainActor
    private func element(_ app: XCUIApplication, labelContaining text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    @MainActor
    private func tab(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        let inBar = app.tabBars.buttons[name]
        return inBar.exists ? inBar : app.buttons[name].firstMatch
    }

    @MainActor
    private func scrollUntilHittable(_ app: XCUIApplication, _ target: XCUIElement) {
        var attempts = 0
        while !target.isHittable && attempts < 12 {
            app.swipeUp()
            attempts += 1
        }
    }

    @MainActor
    private func assertNoJudgement(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        for word in judgement {
            XCTAssertFalse(element(app, labelContaining: word).exists, "畫面不應出現「\(word)」", file: file, line: line)
        }
    }

    @MainActor
    private func attachScreenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
