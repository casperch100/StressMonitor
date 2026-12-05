# 20 Phase 1 HealthKit Technical Spike 結果

執行日期 2026-12-05（Asia/Taipei）。Phase 0 核准後，以 `ceb8e9d` 為基礎檢查環境並執行 Synthetic Fixtures。結論為 **離線 Spike 已通過，iOS 真機路徑 Blocked**。目前停在 Phase 1 審查點。來源計畫見 [SPK-01–08](13-technical-spike.md)。

## 開發環境與真機簽署

| 驗證項目 | 實際證據 | 判定 |
|---|---|---|
| 主機／Swift | arm64，macOS 26.6.2（25G83），Apple Swift 6.3.3；active developer directory 為 `/Library/Developer/CommandLineTools`。 | 已確認 |
| 完整 Xcode | `xcodebuild -version` 要求完整 Xcode；在標準路徑搜尋 Xcode.app，以及以 bundle ID 查 Spotlight，均未找到。 | Blocked |
| SDK 與裝置工具 | macOS SDK 26.5 含 HealthKit framework。`xcrun` 找不到 iPhoneOS、iPhoneSimulator、watchOS SDK、`devicectl` 或 `xcdevice`。 | macOS Verified；iOS／watchOS Blocked |
| 實體裝置 | USB 枚舉未出現 iPhone、iPad 或 Apple Watch。配對及無線裝置狀態無法透過目前的 Xcode 工具確認。 | Blocked |
| 測試簽署 | 目前可見的有效 code-signing identity 為 0。沒有可檢查的 iOS 產物、Team 或 provisioning profile。 | Blocked |
| Apple Developer Program | Apple 公開的 iOS 能力表將基本 HealthKit 列入免費 Apple Developer 欄位。方案是先驗證 Personal Team 的簽署及 entitlement。 | 官方資料已核對；本機簽署待驗 |

Deployment target 尚未決定。Spike 的 macOS 13 套件下限只用於離線命令列程式；此次實際執行版本為 macOS 26.6.2。來源 [Apple iOS 能力表](https://developer.apple.com/help/account/reference/supported-capabilities-ios/) · [Developer Account Overview](https://developer.apple.com/help/account/basics/about-your-developer-account)。

## 四種 HealthKit 資料

| 資料 | 已驗證的 macOS SDK／合成路徑 | 仍待真機證據 |
|---|---|---|
| **SDNN** · `heartRateVariabilitySDNN` | 解析原生型別，建立有界量測視窗及 anchored query。記憶體中的 `0.042 s` 轉為 `42 ms`；樣本 ID、測量起訖與 App 首見時間分開。 | 真機授權後可讀性、Apple Watch 來源資訊、歷史覆蓋、不同世代與場景的樣本間隔。 |
| **HR** · `heartRate` | `1.2 count/s` 轉為 `72 bpm`，保留獨立測量時間。合成 active metadata 只解讀於該筆 HR；缺 metadata 為 unknown。 | Watch 來源、取樣可用性及延遲，motion metadata 的實際存在率與可信情境。 |
| **RHR** · `restingHeartRate` | 合成 `56 bpm` 保留獨立測量時間。同單位的 HR 樣本傳給 RHR mapper 時會被拒絕。 | 歷史覆蓋、RHR 產生與同步節奏、讀取授權變更及來源。 |
| **Heartbeat Series** · `HKSeriesType.heartbeat()` | 四類最小 allowlist 含 series。從 macOS SDK 編譯 `HKHeartbeatSeriesSample`／`HKHeartbeatSeriesQuery` callback 接口。用合成事件檢查最後一筆 beat、`done`、gap、亂序、失敗、取消、逾時與不完整查詢。 | 真實 series 可讀性、數量、offset 與 gap 分布、樣本 count 與 callback 一致性、最大可用區段、來源與間隔是否能當合格 NN。 |

合成測試只建立 `HKQuantitySample`、型別與查詢物件，**未呼叫 HealthKit 授權、執行查詢、讀取或寫入健康資料庫**。`requestReadAccess` 用空 share set，completion 僅代表請求結束。有界空結果與增量零筆分別回報，沒有從空結果推論權限遭拒或樣本應刪除。Apple 亦說明使用者可能只授權有限的歷史範圍。來源 [Apple HealthKit 授權](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data) · [Apple Heartbeat Series Query](https://developer.apple.com/documentation/healthkit/hkheartbeatseriesquery) · [Apple Anchored Object Query](https://developer.apple.com/documentation/healthkit/hkanchoredobjectquery)。

## Synthetic Fixtures 結果

在現有 Command Line Tools，XCTest 模組不可用。改採獨立 SwiftPM 命令列檢查，使用同一套 macOS SDK 且無第三方依賴。由 Repository 根目錄執行：

```sh
swift run --package-path spikes/HealthKitReadSpike \
  --scratch-path /tmp/stressmonitor-healthkit-spike \
  HealthKitReadSpike
```

**Debug 與 Release 各 14/14 通過**。Release 重現時，在指令中加入 `-c release`。每個失敗案例會報告名稱與原因，任何失敗都使執行器回傳非零狀態。Fixture 數字只用於驗算。

| 驗證組 | 案例數 | 證據與追溯 |
|---|---:|---|
| 原生 SDK 型別與查詢 | 2 | 四種類型且 share set 為空；四種類型可建構 full／anchored query。RQ-001–005、DC-01–02。 |
| 數值、時點、視窗及情境 | 5 | SDNN ms、HR/RHR bpm、HR 與 RHR 異時、半開量測窗、metadata 缺失、非有限值與不合法時間。RQ-002–004、RQ-006，BR-02–03、BR-13。 |
| 空結果與資料套用 | 2 | 有界空 vs. 增量無變更；模擬游標、失敗、重送、顯式刪除與各類型隔離。RQ-015–016，BR-15、BR-17，DC-02、DC-09。 |
| Heartbeat callback 與區段 | 5 | 末筆事件納入；首筆 gap 與中途 gap 分段；間隔不足；無完成與筆數不符；無效 offset、錯誤／取消／逾時不輸出部分結果。RQ-005–006，BR-04，DC-03。 |

SPK-05 手算對照使用 `[800, 900, 800] ms`，相鄰差 `100 ms` 與 `−100 ms`，RMSSD 為 `100 ms`。有 gap 的 fixture 得兩段 `[750, 1000] ms` 和 `[1000, 1000] ms`，各為 `250 ms` 與 `0 ms`，單一間隔時回傳 null。該結果只證明已知 Synthetic Fixtures 的算術與分段。真實間隔品質、研究視窗及適用參數待驗。

## 工作包狀態與風險

| 工作包 | 結果 |
|---|---|
| SPK-01、SPK-02 | 環境已查證；iOS 建置、真機簽署、OS 版本、Team、profile、entitlement 與授權 UI 均 Blocked。 |
| SPK-03、SPK-04 | macOS SDK 建構及合成行為 Tested。iPhone HealthKit access、實際 anchored 回傳、Heartbeat series callback 與可見資料 Blocked。 |
| SPK-05 | 合成 RMSSD 算術與分段 Tested。真機 ECG／NN 對照、數值效力及 Phase 2 雙實作驗證尚未開始。 |
| SPK-06 | 未實測 Watch／iPhone 同步、時段頻率、歷史覆蓋、活動與 metadata。可見筆數／延遲均未取得，禁止用 fixture 補值。 |
| SPK-07 | 背景更新維持 Should，待另行核准。 |
| SPK-08 | 記憶體 ledger 已覆蓋游標及失敗語意。SwiftData 選型、實際磁碟交易、migration、Data Protection、備份排除、鎖定及清除待獨立取證。 |

低覆蓋風險仍在。若真機無足夠 heartbeat series，優先驗證 SDNN-only 路徑及其可解讀條件。若 SDNN 也不足，回傳目前無可讀資料或僅呈現可用且具時間的觀察。Phase 1 沿用分數預設關閉，無正式保留期間、量測閾值或 freshness 決策。詳見 [風險登錄](18-risk-register.md)。

## 解除真機阻塞後的驗收

1. 確認完整 Xcode、iOS SDK 與已配對的 iPhone／Watch 型號及 OS。確認 Developer Mode 與可用 Team，先測現有 Personal Team。
2. 在暫時的 iPhone target 僅啟用基本 HealthKit capability，填寫 `NSHealthShareUsageDescription` 並請求四類讀取。檢查已簽 App 的 `com.apple.developer.healthkit` 與 profile 是否一致，留匿名結果。Spike 的 `AppleReadProbe.swift` 與 `ProbeEvidence.swift` 可加入這個 target；`SyntheticChecks.swift` 是 macOS 測試入口。
3. 按類型執行有界查詢，按來源與年齡記錄可見筆數、量測與首見時間。對照空、部分授權、限制歷史及撤回。以有增刪的合成專用資料環境確認 anchored 行為。避免以 Apple Health 的原始私有資料作為分享附件。
4. 對可見 Heartbeat Series 記錄完整回呼、計數、gap 與可用區段。量測清醒靜止、活動、運動後及夜間樣本的可用性；如獲准，再觀察 Watch／iPhone 重新連線。只保留經同意的本機資訊與審查所需的匿名彙整。
5. 將量測覆蓋、實際簽署、時效與 M02 風險寫回 Phase 1，交由專案擁有人決定是否接受合成備援並核准下一階段。
