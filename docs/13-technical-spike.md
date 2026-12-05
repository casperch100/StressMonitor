# 13 Phase 1 Technical Spike 計畫

本頁保留 Phase 0 核准的 Spike 計畫。Phase 1 已執行開發環境檢查與合成備援，真機路徑受阻。實測證據與退出狀態見 [Phase 1 結果](20-phase1-healthkit-results.md)。

## 環境實查

2026-12-05，Asia/Taipei。初始目錄只見空的 `outputs/` 與 `work/`，`git rev-parse` 回報非 Git Repository。新建本機 `outputs/StressMonitor` Repo，分支 main。主機 macOS 26.6.2（25G83，arm64）、Apple Swift 6.3.3（CLT）、Apple Git 2.50.1、Python 3.9.6。`xcode-select -p` 指向 `/Library/Developer/CommandLineTools`。`xcodebuild -version` 要求完整 Xcode，`xcrun` 未找到 iPhoneOS SDK、Simulator SDK 或 simctl。於標準安裝位置搜尋 Xcode.app 沒有結果。初次沙盒查版本受暫存目錄限制，以本機核准執行確認 Swift。iOS SDK、部署版本、Xcode、Team、裝置與配對能力待 Phase 1。

## 事前證據

- Apple 說明免費 Apple 帳號可透過 Personal Team 進行個人真機測試，並受重新 provisioning 等限制。查 Apple iOS 能力表原始 HTML，HealthKit 在 ADP、ADEP、免費 Apple Developer 欄都標示支援。以此判定基本 iOS HealthKit 真機 Spike 可先試 Personal Team，無須先購買；簽署、entitlement、系統提示與 HealthKit 查詢須以實際 Team 驗證。另確認背景 entitlement 的適用性。TestFlight／App Store 發布須有 Apple Developer Program。[REF-A07–A08](19-references.md#apple-平台)
- HealthKit 使用 capability 和 `NSHealthShareUsageDescription`。讀取階段傳空 share set，不啟用 Clinical Records。`requestAuthorization` 的成功值顯示請求流程完成；`authorizationStatus(for:)` 反映分享授權，`getRequestStatusForAuthorization` 表示是否需要請求。空讀取結果不能用於判斷拒絕。[REF-A01–A03](19-references.md#apple-平台)
- Apple 說明 Watch 各活動條件的背景 HR 記錄間隔可變動。Apple Watch Series 12 的新感測與 Recovery HRV 發表提示世代差異；不能把行銷頻率套用到所有裝置、API 樣本或完整 Beat Series。心率 metadata 如 motion context 存在才用於該筆 HR 的解讀，不自動外推到 HRV。Watch 到 iPhone 的同步由 Apple 管理，App 不可保證延遲。[REF-A04–A06、A09、A11](19-references.md#apple-平台)

## 驗證工作包

| ID | 行動 | 證據與通過／阻塞判定 |
|---|---|---|
| SPK-01 | 確認 Xcode 完整安裝、license、active path、Swift、iOS SDK、iPhone OS／Watch OS、配對、Developer Mode、Team；先使用現有 Xcode 或經核准安裝。 | 命令及版本輸出、明確候選 deployment target；建出最小唯讀 Spike target 或記錄阻塞原因。 |
| SPK-02 | 在 Personal Team 啟用 HealthKit、檢視 signed entitlements 及 profile、裝到已知真機；若受限制，查明是否簽署、裝置或能力條件，再評估已有 ADP Team。 | 記錄有效的 `com.apple.developer.healthkit`、簽署類型、用途說明畫面、request outcome。排除憑證與帳號識別。 |
| SPK-03 | 分別測 `heartRateVariabilitySDNN`、`heartRate`、`restingHeartRate`；含前景初次 bounded backfill、空、部分授權、撤回後空、重試、增刪。 | 每種類型記錄能否查詢，正規化 ms／bpm、歷史覆蓋、時間與來源。驗證 UI 和記錄不宣稱拒絕。 |
| SPK-04 | 用 `HKSeriesType.heartbeat()` 查 `HKHeartbeatSeriesSample`，再以 `HKHeartbeatSeriesQuery` 收集 offsets／precededByGap／done／error。測查詢空、錯誤、取消、第一筆有 gap、亂序、系列可用率、最大連續段。 | 真機報告事件數、窗口、來源、stage 與錯誤，且指出 SDK 可否保證 NN。無可用系列時開 MVP 的 SDNN-only 路徑。 |
| SPK-05 | 用 Synthetic Fixtures 手算一段 RMSSD，試連續與有 gap、不能跨段和不足。對真機系列只做本機可用性與匿名統計；與可用參考裝置比較留給 Phase 2。 | 交付研究可行／不足／錯誤結論；完整 Python／Swift reference POC 屬 Phase 2。 |
| SPK-06 | 測自然前景打開、清醒靜坐、日常步行／運動、運動後、夜間、可選靜坐 Mindfulness，標記測次情境。量測 Apple Health 可見時間、Watch／iPhone delay、可用時段、日頻率、分位間隔。藍牙斷開再同步；記來源 metadata 是否如預期。 | 每組列裝置、OS、情境、觀測時間、可讀數／有效數、未知率與延遲；無配對時鐘證據時以 phone 首見延遲估計並標明。避免宣稱背景 cadence 或持續即時 HRV。 |
| SPK-07 | 如 Should 仍有資源，檢查 `HKObserverQuery` 後增量查詢、背景 delivery entitlement、completion、鎖定與去重。 | 真機取證，空結果、前景 fallback 及背景延遲有紀錄。基礎 Must 使用前景可獨立通過。 |
| SPK-08 | 評估本機 protected store、備份排除、側檔、交易／游標、migrations、清除與 pause；全程 synthetic 或採被核准的個人裝置本機檢視。 | 紀錄 SwiftData／替代引擎 decision、鎖定解鎖、故障注入、離線、沙盒與排除備份證據。 |

## 執行順序與退出條件

先 SPK-01–02 完成工具與 Team，再 SPK-03–04 查類型與 gap，同步進行 SPK-06 的跨情境資料紀錄；之後做 SPK-05 與 SPK-08。SPK-07 依 Should 核准安排。歷史可用性以不同資料年齡及樣本類型報告，觀察至少涵蓋運動與靜息及不同日段的計畫由 DEC-04 核准。證據欄位為 Spike ID、裝置／OS、簽署類型、情境、日期範圍、匿名計數、延遲分布、現象、結論、阻塞及後續影響。

無真機或無真實資料時，用 Synthetic Fixtures 證明程式可處理資料分支，真機項標示 Blocked，交付低資料覆蓋與 SDNN-only 的風險判定。退出需分辨文件/API 查證、合成測試及真機證據，列 Phase 2 核准所需參數與阻塞。禁止把使用者的真實健康資料放入 GitHub。
