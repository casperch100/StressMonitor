# Apple Watch 合成資料 Demo

> **2026-12-13 更新（ADR-011、ADR-012、BR-24）**：Watch 改為顯示 iPhone 送來的真實資料摘要，不再有使用者可見的合成示範；本文以下為 Demo 階段的設計與驗證紀錄，作為歷史保留。合成資料只在 Debug 測試中使用（`-uiTestResetDemo`、`-watchDemoLocal`、`-watchDemoLocalOnly`）。

## RQ-026 核准範圍

以 iPhone companion app 交付 watchOS「今日」，顯示最新合成 HRV 與量測時間，並可展開比較區間和原因。共用既有 SDNN 分析與合成政策。此驗收只涵蓋 Demo，AC-026 的真機授權、延遲及健康資料驗證仍待執行。

## 設計決策、流程與資料契約

- SNA：DEV02 的 Watch App 展示 AP01 產出的合成評估摘要；iPhone 與 Watch 都沿用既有 Application、Domain 及 Synthetic Provider。按 ADR-001 保留真實健康資料處理邊界。
- IFD-05 補充：iPhone 的「今日」取得合成評估 → 更新 Watch Connectivity application context → Watch 解碼最新摘要 → 使用者展開「比較依據」。連線或解碼不可用時，Watch 以同一合成來源在本機產生 Demo。
- DC-07 延伸：版本化摘要包含評估狀態、相對方向、可缺的 SDNN（毫秒）及參考區間、量測與計算日期。摘要只能由合成來源（provider provenance 為 `synthetic`）且採合成政策的 Dashboard 建立；政策版本不能代表資料來源，未宣告來源的 provider 一律視為健康資料而拒絕。排除原始樣本、識別碼、評分與歷史。接收端使用 schema 版本驗證並忽略較舊的更新。
- BR-14、BR-16：僅同步合成摘要，Watch 不請求 HealthKit。畫面標示合成資料與來源，量測時間缺失時明示無量測。
- 步數（2026-12-10，[ADR-007](adr/ADR-007-daily-steps.md)、BR-20）：合成摘要新增可缺的 `steps` 欄位，並在 [ADR-008](adr/ADR-008-vitals-display-only.md) 加入合成心率與其量測時間（RQ-039，共十一個欄位），Watch 第一屏在量測時間下方顯示「心率 N 下／分 · 時間」與「步數 N」，沒有時各行不顯示；呼吸率與血氧不上 Watch；真實來源不產生此欄位。細節見 [28](28-daily-steps.md)。
- 範圍儀表（2026-12-10，[ADR-006](adr/ADR-006-range-gauge.md)、BR-18）：Watch 第一屏改為來源一行（合成資料 · 來源 · 計算時間）、狀態、緊湊範圍儀表、HRV 與量測時間，不顯示分數；細節見 [27](27-ui-range-gauge.md)。UI 測試改以來源識別碼與文字等價驗證。
- 顯示選擇（2026-12-09 修正）：Watch 比較 iPhone 摘要與本機結果的計算時間，顯示較新者。系統保存的舊 application context 不可遮住較新的本機結果。來源標籤下方顯示計算時間。來源與計算時間（2026-12-10 調整）放在「合成資料 · 示範」下方、狀態標題之前，不需捲動即可看到。
- 撤回與送出狀態（P3-7、P3-9）：iPhone 離開合成模式時以不含資料的撤回標記更新 application context，Watch 收到後改顯示本機示範。iPhone「今日」在合成模式下顯示最近一次送出示範摘要的時間，或送出失敗；送出代表交給 WatchConnectivity 傳遞，不代表 Watch 已收到。未配對或未安裝 Watch App 時不顯示。
- 文案（P3-8）：iPhone 與 Watch 的狀態標題共用 `StressPresentation` 的同一組文字；Watch 本機儲存失敗時顯示「目前無法載入示範資料」，不再以「目前無法比較」代替。
- 新鮮度（BR-07、BR-08）：Watch 於顯示時以量測時間判斷，超過合成政策的 `freshFor`（2 小時）即顯示「這是一陣子前的量測」（與 iPhone 的過期文案相同；2026-12-13 前為「上一筆量測已有一段時間」），不沿用送出端當時的方向。畫面每分鐘重評，回到前景時重新產生本機結果。

## 驗收與追溯

RQ-026 → DEV02、AP01 → IFD-05 → BR-14、BR-16 → DC-07 → AC-026 → TC-026-D。

TC-026-D 驗收 Watch 啟動畫面的合成標示、最新狀態、HRV、量測時間與可展開的比較依據；以編碼整合檢查覆蓋合法摘要、政策限制與版本。配對傳輸與延遲須另取證。真機驗證 Blocked、UAT 待執行、0–100 分數關閉。

## 本機驗證（2026-12-09）

- 9 項單元檢查、11 項整合檢查及 6 項原始碼／設定隱私檢查通過。
- watchOS Simulator SDK 建置通過。未簽署的 iPhone Release 平台建置通過，確認在 `StressMonitor.app/Watch/` 內包含 companion，且其 `WKCompanionAppBundleIdentifier` 與 iPhone 一致。
- watchOS 26.5（23T570）安裝完成。Series 11（46mm）與 iPhone 17 Pro（iOS 26.5）模擬器已配對。
- `testTodayAndComparison` 通過，驗證合成標示、HRV、量測時間、展開參考範圍及收起比較依據。
- 來源標籤位置（已執行，2026-12-10）：Watch 內容更新後 ScrollView 會回到頂端，原本位於底部的來源與計算時間容易被忽略，因此移到第一屏。`testTodayAndComparison` 新增不捲動即可點選（`isHittable`）來源標籤與計算時間的斷言；配對測試不再需要向上滑動。結果：MVPChecks 11/11、MVPUnitChecks 9/9、privacy_audit 7/7；`testTodayAndComparison` 在 SE 3（40mm）與 Series 11（42mm）通過；已配對模擬器 `testPairedPhoneSummary` 與 `testPairedPhoneRetraction` 通過。反向驗證：在 40mm 把標籤放回底部時，兩項第一屏斷言都失敗。
- 撤回自動化（已執行，2026-12-10）：Watch 接收規則抽成純函式 `WatchDemoContext`（StressApplication），`WatchDemoConnection` 只轉送系統回呼。MVPChecks 新增撤回清除摘要、撤回後再收摘要、較舊摘要不取代較新者，以及忽略未知、損毀、`false` 撤回與不支援 schema 的 context。新增配對 UI 測試 `testPairedPhoneRetraction`：Watch 先顯示本輪 iPhone 摘要，iPhone 以 Debug 限定的 `-uiTestAppleHealthMode` 重新啟動（走與「設定」切換相同的模式變更，不讀健康資料、不請求權限）後，Watch 改為「手錶本機示範」；重新開啟 Watch App 後仍不出現已撤回的摘要。`verification/watch_paired_ui_test.sh` 改以測試輸出的 `STRESSMONITOR_MARK` 標記決定 iPhone 重新啟動時機，取代固定等待，並依序執行兩個配對測試，結束時把 iPhone 重新啟動回示範資料。結果：MVPChecks 11/11、MVPUnitChecks 9/9、privacy_audit 7/7；已配對模擬器 `testPairedPhoneSummary`（約 11 秒）與 `testPairedPhoneRetraction`（約 24 秒）通過；Series 11（42mm）上 `testTodayAndComparison` 通過，兩個配對測試依設計 skip。反向驗證：讓 Watch 忽略撤回時，MVPChecks 與 `testPairedPhoneRetraction` 都失敗。實機 Release（arm64）建置不含 `-uiTestAppleHealthMode`。
- P3 修正（已執行，2026-12-10）：MVPChecks 11/11、MVPUnitChecks 9/9、privacy_audit 7/7（第 7 項允許摘要與撤回標記兩種 context；加入第三種 key 時失敗）；macOS、iPhone 模擬器建置與 `testTodayAndComparison` 通過。已配對模擬器：`testPairedPhoneSummary` 以腳本通過；iPhone「今日」顯示「已送出示範摘要給 Apple Watch」與時間；iPhone 重新整理後 Watch 顯示「來自 iPhone 的示範」，切換至 Apple 健康後改為「手錶本機示範」，切回示範資料後再顯示新的 iPhone 摘要。撤回流程當時為手動截圖驗證（自動化測試見下一項）；切換時未請求 HealthKit 權限。
- P2-6 處理（已執行，2026-12-09）：保留 iPhone 內嵌 Watch companion 的單一建置路徑，避免另設不含 Watch 的版本而誤發行。新增 `verification/check_toolchain.sh` 檢查 Xcode、iOS／watchOS SDK 及 Simulator runtime，缺少時提示 `xcodebuild -downloadPlatform`；README 與 Phase 3 啟動方式註明需求。本機完整環境通過；以替身指令模擬缺少 watchOS 與缺少 Xcode 時正確失敗。未在實際缺少 watchOS 平台的 Mac 重現 Xcode 的建置錯誤。
- P2-5 修正（已執行，2026-12-09）：MVPChecks 以未宣告來源、但套用合成政策的 provider 驗證不能產生 Watch 摘要；移除來源閘門時此檢查失敗。privacy_audit 增至 7 項，新增 WatchConnectivity 僅限 `WatchDemoConnection.swift`、只用一次 `updateApplicationContext` 傳送 `WatchDemoSummary`、禁止其他傳輸 API，且只有 Mock provider 宣告合成來源；將 HealthKit provider 改成合成來源或加入 `transferUserInfo` 時此檢查失敗。
- 修正後（已執行，2026-12-09）：MVPChecks 加入顯示選擇與新鮮度邊界檢查。Debug 設定加入 `ONLY_ACTIVE_ARCH = YES`，避免 Watch target 多建 x86_64 而找不到 `StressWatchUI`。`testTodayAndComparison` 在 Series 11（42mm）通過。`testPairedPhoneSummary` 以腳本在已配對模擬器通過：iPhone 重新啟動前，保存的舊 context 未遮住本機結果；重新啟動約 3 秒後顯示本輪 iPhone 摘要。測試設計：`testTodayAndComparison` 以 `-watchDemoLocalOnly` 隔離 iPhone context 並清空本機儲存，斷言來源為手錶本機。`testPairedPhoneSummary` 只接受計算時間晚於本輪開始的 iPhone 摘要，須以 `verification/watch_paired_ui_test.sh <iPhone UDID> <Watch UDID>` 執行。
- 修正前紀錄：`testPairedPhoneSummary` 通過。啟動配對 iPhone 的合成資料版後，Watch 顯示「來自 iPhone 的示範」。此測試需要先啟動 iPhone app，並以 `TEST_RUNNER_STRESSMONITOR_TEST_PAIRED_PHONE=1` 啟用。
