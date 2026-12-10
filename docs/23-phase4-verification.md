# 23 Phase 4 驗證報告

日期為 2026-12-06（Asia/Taipei），基準 commit 為 `4d30db5`。Phase 3 已通過審查。Phase 4 執行可在本機取得的工程、演算法、資料品質與隱私驗證，並建立 [UAT 驗收計畫](24-uat-plan.md)。**iOS 真機驗證維持 Blocked，0–100 分數維持關閉。** 本階段停在審查點。

## 單元與整合測試

執行環境為 macOS 26.6.2、Swift 6.3.3、macOS SDK 26.5、Python 3.9.6。使用隔離的 Synthetic Fixtures 與本機目錄，未讀取個人健康資料。SwiftPM 編譯 Domain、Application、Infrastructure、SwiftUI／Swift Charts 與共用 App 入口。

| 檢查 | Debug | Release | 證據 |
|---|---:|---:|---|
| MVP 單元 | 9／9 | 9／9 | `MVPUnitChecks`。原生純 Swift 邏輯，包括資料時間、基準、日曆、Heartbeat 摘要及關閉分數。 |
| MVP 整合 | 10／10 | 10／10 | `MVPChecks`。覆蓋 Mock 健康資料、部分成功、交易回復、版本歷史、清除、暫停、復原與在途更新。 |
| HealthKit 技術 Spike | 14／14 | 14／14 | `HealthKitReadSpike`。macOS SDK 原生型別與合成回呼。 |
| Phase 2 Python／Swift | 37／37 | 37／37 | `compare.py`。比對獨立預期值、兩語言輸出、固定輸入可重現與非合成輸入拒絕。 |

新增的回歸檢查先重現三項失敗，再修正來源行為：

1. 非有限測量時間現在由 Domain 拒絕。這類無法安全保存的批次維持該類舊快照與 cursor。其他合格類型可以提交。
2. 查詢期間產生或送達的合格量測，依頁面實際回覆時間與同步結束時間處理。檢查證明合理的晚到樣本會留下歷史紀錄與完成時間。
3. 初次觀測時間早於量測結束時會拒絕讀值。同 UUID 且量測內容相同的有效重讀可以修復此時間分類。已接受的量測仍會去重。

以上對應 TC-006、TC-011、TC-013、TC-015、TC-016。

## 演算法驗證

- **M01** 的 MVP 單元檢查以獨立 Phase 2 已知向量交叉比對。合格歷史 `[10,20,30,40] ms` 得 `17.5／25／32.5 ms`，邊界含等值。檢查過期邊界、資料天數、平坦分位帶、來源／測量方法／窗口分組、晚到與固定輸入可重現。
- **M02／M03** 維持 Synthetic 研究驗算。M02 合格 NN、缺口及加權有效相鄰對的算術通過。M03 驗算 raw SI 與直方圖起點敏感度。真實 Apple Watch 的 NN、資料覆蓋與對時／參考驗證仍無證據。
- **分數閘門** 研究與 MVP 單元皆驗過 `score: null`，並拒絕將數值 `0`、`50`、`100` 解碼成既存 MVP 評估。比較政策仍限合成資料。保留 PARAM-01～08 的核准程序。見 [Phase 2 研究證據](21-phase2-algorithm-poc.md)。

## 資料品質驗證

| 檢查面向 | 工程證據 | 尚待取得 |
|---|---|---|
| SDNN／HR／RHR | 檢查單位、非有限值、HR／RHR 正值、合法的 0 ms SDNN、未來時間、觀測順序、空集合。基準不混入其他類型、來源或活動狀態。 | iPhone 真實來源／可讀樣本、授權範圍、日常可比性。 |
| Heartbeat Series | Adapter 使用同一個單元受測的純 Swift 累加器。測過 gap、最長連續段、最後一筆、重複、非有限／越界 offset、筆數不符、終止後不能重啟。Phase 1 合成另覆蓋取消與逾時。 | iPhone 真實 callback、樣本量、數量一致性、同步與合格 NN 證據。 |
| 時序、缺口與重試 | 春秋 DST、七個日曆日、當日仍開放、缺日不補零、量測及檢查時間分離。交易失敗、格式錯誤及晚到資料均有隔離、重讀與去重測試。 | iOS 設備時區變更、真實 HealthKit anchor、取消與重授權行為。 |

## 隱私審查

| 項目 | 狀態及證據 |
|---|---|
| 授權與資料最小化 | **Verified（原始碼／設定，Phase 4 當時）**。四種類型、空 write set、單一 HealthKit entitlement、無寫入用途說明。示範為預設，需使用者主動切換 Apple 健康。介面依讀取實際結果顯示，空結果維持中性。 |
| 本機、無外傳 | **Verified（程式／macOS 合成路徑）**。無執行時網路／分析、雲端、分享或第三方依賴整合。`sandbox-exec` 阻擋網路的對照回傳 EPERM，Release 合成整合檢查 10／10 通過。 |
| 隔離、清除與備份 | **Tested（合成）**。來源目錄分離，原子存檔、清除後暫停、在途更新失效。程式碼檢查 iOS 檔案保護與備份排除。實際 iOS 鎖定、備份、檔案屬性與符合適用保護的 storage environment 維持 **Blocked**。 |
| 預覽及可及性 | 非活躍畫面新增本機遮蔽，避免直接顯示量測內容。程式與 macOS 編譯已確認，iOS App Switcher 擷取時序、鎖定與 VoiceOver 覆核維持 **Blocked**。 |

所有 6 項原始碼／設定自動檢查通過。隱私審查區分程式證據與 iOS 實際行為。來源 [Apple HealthKit 授權說明](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data) · [Apple App Review Guidelines `5.1.3](https://developer.apple.com/app-store/review/guidelines/#health-and-health-research) · [Apple 備份排除 API](https://developer.apple.com/documentation/foundation/urlresourcevalues/isexcludedfrombackup) · [Apple App Switcher 快照](https://developer.apple.com/library/archive/qa/qa1838/_index.html)。

## UAT 與仍待驗證的項目

[UAT 計畫](24-uat-plan.md) 已包含 6 個任務、招募對象、候選通過門檻、匿名紀錄欄位與重測規則。尚待審查核准與實際執行。使用者理解與健康指標有效性維持 **待 Validated**。

| 取證項目 | 對應 | Blocked／待驗原因與解除條件 |
|---|---|---|
| iOS 建置與簽署 | TC-001、TC-019 | iOS SDK 與完整 Xcode 缺失，未簽署的 Simulator 建置也被 `xcode-select` 阻擋。使用相容 Xcode、Simulator runtime、Personal Team 或有效測試 Team 取證。 |
| iPhone／Watch 資料 | TC-001–006、TC-016 | 等待配對真機。記錄四種類型可讀性、健康資料權限、來源、同步延遲、anchor、斷線與連線恢復、時段／活動、Heartbeat gap 等。僅留經核准的匿名彙整。 |
| 裝置隱私 | TC-018 | 檢查 signed entitlements、鎖定檔案、清除、備份排除、離線模式與 App Switcher。需 iPhone 及測試資料。 |
| iOS UI 與 UAT | TC-010、TC-014、TC-015、TC-019 | 待安裝 iOS 測試 build 並核准 UAT 招募與門檻。測繁中、VoiceOver、大字、深色、文案與缺口。 |
| 科學效力 | TC-007–009 | 等待取樣覆蓋、有效 NN 與 Apple Watch／ECG 配對證據及核准政策。維持分數關閉。 |

AC-001～020 仍以 [追溯矩陣](14-traceability-matrix.md) 為驗收入口。TC-020 已編譯驗證 Domain 依賴分層。TC-034～035 的 App 隱私申報留待發行階段。

## 重現方式

在 Repository 根目錄執行。下列調用只使用合成資料及暫存目錄。

```sh
swift build --package-path mvp --scratch-path /tmp/stressmonitor-phase4
/tmp/stressmonitor-phase4/debug/MVPUnitChecks
/tmp/stressmonitor-phase4/debug/MVPChecks /tmp

swift build -c release --package-path mvp --scratch-path /tmp/stressmonitor-phase4
/tmp/stressmonitor-phase4/release/MVPUnitChecks
/tmp/stressmonitor-phase4/release/MVPChecks /tmp

python3 mvp/verification/privacy_audit.py
/usr/bin/sandbox-exec -p '(version 1)(allow default)(deny network*)' \
  /tmp/stressmonitor-phase4/release/MVPChecks /tmp
```

iPhone 專案、Info.plist、entitlement 與共享 scheme 以結構驗證通過。Phase 5 尚未進入。

> 2026-12-10 附註：Phase 4 之後讀取類型增為七種（ADR-007、ADR-008）。上表「四種類型」是當時的驗證紀錄，未重新驗證七種的真機行為。設定頁說明、Info.plist、隱私政策與實際請求的一致性，改由 privacy_audit 第 1 項自動檢查（審查 M2）。
