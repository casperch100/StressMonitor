# ADR-011 · Watch 顯示 iPhone 算好的真實資料摘要

**狀態**　已採用（擁有人 2026-12-13 於對話核准）（2026-12-13 擁有人決定真實資料要能到 Watch，並選擇「iPhone 算好傳摘要」）。**取代**　BR-14、BR-16 中「Watch 只接收合成摘要」的部分，以及 DC-07 的 Watch payload 白名單。**追溯**　RQ-026、RQ-039；BR-11、BR-14、BR-16；DC-07。**關聯**　D1（維持 iPhone 為主、不做獨立 Watch）。

## 背景

Watch 目前只顯示合成示範（WatchDemoSummary 需同時是合成來源與合成參數）。擁有人要拿掉示範資料，並希望在手錶上看到自己的真實數據。

## 決定

- iPhone 在每次讀取 Apple 健康後，產生一份**最小摘要**，用既有的 `updateApplicationContext` 傳到**使用者自己配對的 Apple Watch**。
- 摘要欄位白名單：狀態標題、HRV 數值與量測時間、範圍儀表位置（可比較時）、心率與量測時間、今日步數與截至時間、計算時間、資料版本。**不含**呼吸率、血氧、感受紀錄、心跳序列、原始樣本。
- Watch 只顯示摘要與時間，舊摘要依量測時間標為「這是一陣子前的量測」（BR-11）。沒有摘要時顯示「請在 iPhone 開啟 StressMonitor」。
- Watch **不讀 HealthKit**、不儲存歷史，只保留系統的最後一份 application context。iPhone 暫停或清除時送出撤回，Watch 立即清空。
- Watch 不再有本機合成示範。

## 隱私審查重點

- 資料只在使用者自己的 iPhone 與配對的 Watch 之間傳遞（Apple 的 WatchConnectivity），不經第三方、不上雲、不寫遙測（BR-14 的精神不變）。
- privacy_audit 第 7 項改為：payload 型別與欄位白名單、唯一出口、暫停／清除必送撤回、payload 不含呼吸率、血氧、感受紀錄。

## 替代方案

| 方案 | 結論 |
|---|---|
| Watch 自己讀 Apple 健康 | 延後：工作量大、部分推翻 D1，且手錶真機尚未能安裝驗證。 |
| 維持合成示範 | 拒絕：擁有人要求拿掉示範資料。 |

## 風險

- 只有 iPhone App 被打開並讀取時才會更新（目前沒有背景更新，RQ-023）。手錶上的時間必須清楚。
- 手錶真機安裝目前暫停，只能在模擬器驗證；真機驗證列為 Blocked。

## 驗證紀錄（2026-12-13）

- MVPChecks：真實摘要標示 Apple 健康、不重算過期；暫停與沒有可顯示資料時不產生摘要；payload 白名單含 `provenance`、schema 2 新 key。privacy_audit 第 7 項加入白名單與撤回路徑，加入 `oxygenSaturation` 欄位時失敗（已還原）。
- Watch UI（SE 3 40mm）：`testTodayAndComparison`、新增 `testNoSummaryAsksToOpenIPhone` 通過。測試用參數改由套件解析（App target 沒有 DEBUG 旗標）。
- 配對測試：**未驗證**。原本的「StressMonitor Demo」配對 iPhone 在 Xcode 27 下已不存在；改用現有的 iPhone 17 + Apple Watch Ultra 4 配對時，iPhone 端未偵測到已安裝的 Watch App（沒有送出狀態），Watch 正確顯示「請在 iPhone 開啟 StressMonitor」。同一組配對跑**未修改的 main（ac1d9d0）**也以相同方式失敗，判定為新配對模擬器的環境問題，不是本次改動造成。真機驗證仍 Blocked。
