# TestFlight 執行稿

**狀態為本機草稿，等待專案擁有人核准上傳。** 此稿涵蓋第一個內部 build、外部測試及後續移交 App Review 的取證。七類 HealthKit 資料（2026-12-10 起含步數、呼吸率與血氧飽和度）的真機驗證維持 Blocked，UAT 待執行，所有預期評估的 `score` 均為 null。

## 上傳前

1. 以支援上傳的 Xcode 與 iOS SDK 開啟 `mvp/StressMonitor.xcodeproj`。目前候選為 `StressMonitor` scheme、Bundle ID `com.casperch100.StressMonitor`、版本 `0.4.0`、build `2`、iOS 17 部署下限。Bundle ID、版本與 build 需與 App Store Connect 記錄及已上傳歷史核對。
2. 選擇已確認的 Apple Developer Program Team，核對 App ID、HealthKit capability、distribution signing 及 profile。App Store Connect 先建立 iOS app record，檢查帳號有上傳所需角色並完成適用協議。Personal Team 的真機開發簽署與 TestFlight 發布資格分開取證。
3. 在 Simulator 或受控裝置確認 Release build 只使用 Apple 健康、沒有示範模式入口（ADR-012、BR-23），並留下冒煙測試結果；截圖與分享材料改用 Debug 測試版的合成資料。產出 signed Archive，檢查 build 對應 commit、SDK、簽署、entitlements、bundle 資源、隱私報告、App Icon 及 export compliance 決策。
4. 確認測試聯絡與收件 email 可用。實際上傳前取得擁有人核准，選定受限測試對象。上傳後等 Apple 處理完成，記錄 processing status、實際 build number 及 export compliance 狀態。

Apple 自 2026-04-28 起要求以 Xcode 26 或更新版與 iOS 26 SDK 上傳 iOS app。上傳 SDK 要求與 App 的部署下限分開。實際上傳前重查。[Apple SDK 最低要求](https://developer.apple.com/support/upcoming-requirements/) · [建立 app record](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app/) · [上傳 build](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds)

## 內部與外部測試

| 階段 | 操作稿 | 證據 |
|---|---|---|
| 首輪內部 | 建立私有群組 `StressMonitor Internal`，手動加入具 App Store Connect 存取的核准測試者。第一輪使用合成示範。若選擇 `TestFlight Internal Only`，核對 build 標示，後續需要另行上傳可分發的 build。 | build number、群組範圍、首次安裝、三頁操作、Score 閘門、回饋收件、操作日期。 |
| 外部 Beta | 先完成內部合成冒煙、裝置問題分級、對外文案與隱私資訊核對。待擁有人核准外部名單及送審後，使用適用 build，填 Beta App Review Information，以受控邀請方式分發。首個外部 build 需 TestFlight App Review，後續依 Apple 判定。 | Beta review status、已核准名單的匿名數量、UAT build 及任務結果。 |
| 停用或換版 | 發現隱私、資料錯誤或資料遭誤讀的阻塞時停用該 build，保留匿名問題摘要。以新 build number 修復並重驗。 | 停用／替換時間、修正 commit、重測結果。 |

每個 TestFlight build 可測至多 90 天。Apple 文件列內部最多 100 位具存取權的 App Store Connect 使用者及外部最多 10,000 人。本案首輪只安排擁有人核准的對象。`TestFlight Internal Only` build 無法轉為外部測試或送公開發行。[TestFlight 概觀](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/) · [內部測試](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers/) · [外部測試](https://developer.apple.com/help/app-store-connect/test-a-beta-version/invite-external-testers/)

## Beta 欄位稿

| 欄位 | 草稿值 |
|---|---|
| Beta App Description | StressMonitor 是用於查看 HRV、心率及量測趨勢的 iPhone MVP。開啟即使用合成示範資料，可查看今日、近七天與設定。0–100 分數停用。 |
| Feedback Email | 【待核准的 Beta 回饋信箱】 |
| Beta App Review Contact | 【待核准的聯絡姓名、email、電話】 |
| Sign-in required | 否。App 無帳號；合成模式可體驗三頁。 |
| What to Test | 檢查今日量測與時間、近七天缺日、個人參考，以及設定的暫停、清除和恢復。測試使用合成示範。回饋可附操作步驟、App build、iOS 版本及合成畫面。請先遮除聯絡資訊與健康資料。 |

回饋紀錄欄位為匿名 ID、build、OS／機型、情境、重現步驟、觀察、嚴重度、修正版本與重測結果。若收到意外附上的健康資料，先限制存取與查核處理，不複製到 GitHub、外部工單或共享報告。UAT 執行仍依 [UAT 驗收計畫](../24-uat-plan.md)。TestFlight 由 Apple 處理邀請及平台回饋，Beta 隱私聲明需核對實際收件及保存範圍。[提供測試資料](https://developer.apple.com/help/app-store-connect/test-a-beta-version/provide-test-information/)
