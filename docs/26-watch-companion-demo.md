# Apple Watch 合成資料 Demo

## RQ-026 核准範圍

以 iPhone companion app 交付 watchOS「今日」，顯示最新合成 HRV 與量測時間，並可展開比較區間和原因。共用既有 SDNN 分析與合成政策。此驗收只涵蓋 Demo，AC-026 的真機授權、延遲及健康資料驗證仍待執行。

## 設計決策、流程與資料契約

- SNA：DEV02 的 Watch App 展示 AP01 產出的合成評估摘要；iPhone 與 Watch 都沿用既有 Application、Domain 及 Synthetic Provider。按 ADR-001 保留真實健康資料處理邊界。
- IFD-05 補充：iPhone 的「今日」取得合成評估 → 更新 Watch Connectivity application context → Watch 解碼最新摘要 → 使用者展開「比較依據」。連線或解碼不可用時，Watch 以同一合成來源在本機產生 Demo。
- DC-07 延伸：版本化摘要包含評估狀態、相對方向、可缺的 SDNN（毫秒）及參考區間、量測與計算日期。摘要編碼限制於合成評估，排除原始樣本、識別碼、評分與歷史。接收端使用 schema 版本驗證並忽略較舊的更新。
- BR-14、BR-16：僅同步合成摘要，Watch 不請求 HealthKit。畫面標示合成資料與來源，量測時間缺失時明示無量測。

## 驗收與追溯

RQ-026 → DEV02、AP01 → IFD-05 → BR-14、BR-16 → DC-07 → AC-026 → TC-026-D。

TC-026-D 驗收 Watch 啟動畫面的合成標示、最新狀態、HRV、量測時間與可展開的比較依據；以編碼整合檢查覆蓋合法摘要、政策限制與版本。配對傳輸與延遲須另取證。真機驗證 Blocked、UAT 待執行、0–100 分數關閉。

## 本機驗證（2026-12-09）

- 9 項單元檢查、11 項整合檢查及 6 項原始碼／設定隱私檢查通過。
- watchOS Simulator SDK 建置通過。未簽署的 iPhone Release 平台建置通過，確認在 `StressMonitor.app/Watch/` 內包含 companion，且其 `WKCompanionAppBundleIdentifier` 與 iPhone 一致。
- watchOS 26.5（23T570）安裝完成。Series 11（46mm）與 iPhone 17 Pro（iOS 26.5）模擬器已配對。
- `testTodayAndComparison` 通過，驗證合成標示、HRV、量測時間、展開參考範圍及收起比較依據。
- `testPairedPhoneSummary` 通過。啟動配對 iPhone 的合成資料版後，Watch 顯示「來自 iPhone 的示範」。此測試需要先啟動 iPhone app，並以 `TEST_RUNNER_STRESSMONITOR_TEST_PAIRED_PHONE=1` 啟用。
