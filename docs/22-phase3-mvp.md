# 22 Phase 3 iPhone MVP

Phase 2 已通過審查。Phase 3 建立 iPhone MVP、預設使用合成資料的三頁流程、唯讀 HealthKit adapter，以及本機資料保存與重試。**iOS 建置／真機驗證維持 Blocked，0–100 分數維持關閉。** 目前停在 Phase 3 審查點。

## 啟動方式

- iPhone 路徑使用 [StressMonitor.xcodeproj](../mvp/StressMonitor.xcodeproj/project.pbxproj) 的 `StressMonitor` scheme。開啟 `mvp/StressMonitor.xcodeproj`，使用支援 Swift 6 的 Xcode，先選 iOS Simulator 試跑合成模式。候選部署下限為 iOS 17，Bundle ID 為 `com.casperch100.StressMonitor`。正式發行識別與支援版本待審查。自 RQ-026 起，iPhone target 內嵌 Watch companion，建置與 Archive 也需要 watchOS 平台；先執行 `mvp/verification/check_toolchain.sh` 確認。
- 真機需選擇已授權的 Apple Development Team，檢查 HealthKit capability 與用途說明。App 進入 Today 時使用合成資料。在 Settings 主動切換至 Apple 健康並請求唯讀權限後，檢查四個資料類型的可見結果。權限請求完成與實際讀取分開呈現。
- macOS 編譯與可選的本機預覽共用 [Swift 套件](../mvp/Package.swift)、App 入口及三頁。預覽只提供合成模式。在完整 Xcode 到位前，依下方自動化指令可重現核心驗收。

## Must 實作對照

| 需求 | 入口與行為 | 本階段證據 |
|---|---|---|
| RQ-001–005 | Settings 管理資料來源、唯讀授權與可讀性。SDNN 使用原生 ms 與增量 anchor；HR、RHR 以 bpm 及獨立測量時間顯示。Heartbeat Series 提供數量、gap、最長連續段及測量到 App 首讀的差值。 | 原生 adapter 已用 macOS SDK 編譯。合成量測、四類資料狀態及摘要已走同一應用流程。iOS 授權、真實資料與延遲待驗。 |
| RQ-006–011 | Today 顯示最近候選、品質／情境狀態、原因、測量及計算時間。僅合成資料使用 Phase 2 合成政策建立 SDNN 個人基準。分數序列化固定為 null，數值分數無介面。 | 合成對照、過期、基準不足、錯誤與固定時間自動化檢查。Apple 健康模式可讀合格原始量值。實際比較參數待核准。 |
| RQ-012–014、RQ-019 | Today 顯示當日測量點。Trends 顯示含今天七個日曆日、缺資料日期、量測清單與歷史觀察版本。Settings 顯示基準、可用性、限制、隱私及版本。SwiftUI 使用繁中預設、系統色及字級，圖表有可朗讀清單，分組使用圖形符號。 | 日曆與 DST 受測，SwiftUI／Swift Charts 已編譯。iOS 畫面、Dynamic Type、VoiceOver 及操作驗收待執行。 |
| RQ-015–018 | 查詢錯誤、來源不可用、空結果、增量沒有新增／刪除及儲存失敗各有狀態。UI 提供重試及查看設定。資料、版本與游標以單一原子檔案保存，清除後暫停匯入。兩種來源分開保存。 | 合成測試覆蓋部分成功、刪除撤下、重開、錯誤回復及在途查詢。iOS 鎖定、磁碟故障及備份行為待真機驗收。 |
| RQ-020 | Domain 用 Foundation 值型別。Application 經 provider 與 snapshot store ports，Infrastructure 串原生 HealthKit 或 Mock，Presentation 只讀應用投影。 | 四層套件編譯成功。 |

真實 SDNN 的量測情境及可比性仍待驗。M02 保留於研究 POC，尚未用 Watch 間隔建立 RMSSD 基準。原始心跳 offsets 在 Apple Health callback 當下用於摘要，App 的本機快照只保存必要摘要。差值會受到首次開啟查詢等因素影響，不能當作實際同步耗時。

## 資料一致性與隱私

- Synthetic Provider 是每次 App 啟動的預設來源。Apple Health 模式須由 Settings 主動切換，兩種來源的 Application Support 資料目錄獨立。即時判斷不把任一來源的空查詢視為拒絕或將舊資料當成剛讀到的資料。查詢失敗仍可查看先前儲存的歷史。
- SDNN 固定原始 cursor 的查詢起界。新匯入預設查詢近 35 個日曆日，作為工程讀取範圍。每次成功提交將游標、資料及版本放在同一 revision。單類型查詢失敗保留舊 cursor，其他成功類型可以保存。明確刪除撤下所有依賴該量測的本機版本。本機保留期限仍是 DEC-05。
- 返算歷史保留樣本測量時間與本次評估使用的 as-of 時間。歷史比較以量測當時的時效語意檢查，查詢先前快照可看舊版本。最新狀態仍按目前時間判斷。
- 目錄標記排除備份，iOS 使用檔案完整保護。清除原子替換成空白的暫停快照，應用層廢棄清除前發出的查詢結果。App 透過其唯讀能力使用 Apple Health，程式無遙測、網路端點、第三方依賴或健康資料分享入口。保護屬性與備份仍需 iOS 實測。[Apple HealthKit 授權](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data) · [Apple 備份排除 API](https://developer.apple.com/documentation/foundation/urlresourcevalues/isexcludedfrombackup)

## 自動化檢查

由 Repository 根目錄執行。檢查採隔離的合成資料目錄，測試後刪除。

```sh
swift run --package-path mvp --scratch-path /tmp/stressmonitor-mvp MVPChecks
swift run -c release --package-path mvp --scratch-path /tmp/stressmonitor-mvp MVPChecks
swift build --package-path mvp --scratch-path /tmp/stressmonitor-mvp --product StressMonitorPreview
```

| 檢查組 | 涵蓋 |
|---|---|
| Mock 流程 | 最新狀態、HR／RHR、Heartbeat 摘要與時間、今日／七日、重試去重、重開、強制 null score。 |
| 異常情境 | 缺少、過期、無效、活動、查詢失敗、平台不可用。 |
| 分組與日曆 | 正確基準數值、跨來源／運動／其他指標隔離、DST、缺口及保留合法 0 ms。 |
| 同步交易 | 部分成功、增量零筆、顯式刪除、基準相依歷史撤下。 |
| 本機故障 | 寫入失敗不前移 revision、重試、清除、跨重啟暫停及明確恢復。 |
| 在途查詢 | 清除前發出的查詢不能回填。 |
| 損毀快照 | 顯示本機儲存失敗，保留檔案直至使用者確認清除。 |

**Debug 與 Release 各通過 7／7 組 MVP 檢查。** 既有 Phase 1 合成檢查 14／14、Phase 2 跨語言合成比對 37／37 也重跑通過。

環境為 macOS 26.6.2、Swift 6.3.3、macOS SDK 26.5。未取得完整 Xcode 或 iOS SDK。Swift Package 的 Apple API 與 SwiftUI 編譯屬 macOS 證據。iPhone 專案、scheme、Info.plist 與 entitlement 另以結構檢查核對，Xcode 建置與簽署仍待驗。產品驗收仍依 [AC-001–020](15-acceptance-criteria.md) 與 [測試計畫](16-test-plan.md)。

## 階段狀態

合成流程與本機儲存已 Implemented／Tested。畫面套件與原生 adapter 有 macOS 編譯證據。iOS Simulator、真機健康資料與簽署、儲存保護、VoiceOver／Dynamic Type 實機行為仍待驗。科學與 UAT 驗證未取得。待專案擁有人審查後再進入 Phase 4。
