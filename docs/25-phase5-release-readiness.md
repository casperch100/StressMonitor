# 25 Phase 5 發布準備與阻塞矩陣

日期為 2026-12-06（Asia/Taipei），以 Phase 4 的 `5b5f6ce` 為基準。Phase 4 已通過審查。**離線發布資料已備，發布停在 Phase 5 核准點。** 真機驗證維持 **Blocked**，UAT **待執行**，0–100 分數維持 **關閉**。準備範圍是本機原始碼、草案及可重跑驗證。

## 本機交付

| 交付 | 用途 |
|---|---|
| [TestFlight 執行稿](release/01-testflight.md) | 上傳前置、內外部群組、Beta 描述、What to Test、回饋與 build 紀錄。 |
| [App Store Connect 欄位稿](release/02-app-store-connect.md) | 繁中稿、Reviewer 路徑、首次版本選項與截圖素材計畫。 |
| [隱私政策草稿](release/03-privacy-policy.md) | 消費者可讀的資料目的、裝置端處理、撤回、清除與 Beta／客服內容。 |
| [App Privacy 與 Manifest 對照](release/04-app-privacy-disclosure.md) | 對照問卷與資料實作。`PrivacyInfo.xcprivacy` 已加入 iPhone target 的 Resources。 |
| [送審檢查清單](release/05-review-checklist.md) | 本機 Archive、TestFlight、App Review 與公開發行各自核准。 |
| [支援頁草稿](release/06-support-draft.md) | Support URL 的頁面內容及聯絡欄位。 |

## 發布阻塞與解除條件

| ID | 項目／狀態 | 解除條件與證據 |
|---|---|---|
| REL-01 | **Blocked · Xcode、iOS SDK、iOS Archive** | 此 Mac 目前只有 Command Line Tools。安裝或使用具完整 Xcode／iOS SDK 的 Mac，先完成 Simulator 冒煙與 Release Archive。查證日 Apple 要求 Xcode 26 或更新版與 iOS 26 SDK。專案的 iOS 17 仍是部署下限候選。[Apple SDK 要求](https://developer.apple.com/support/upcoming-requirements/) |
| REL-02 | **待擁有人確認 · Team 與 App Store Connect** | 核對 Apple Developer Program 會員資格、Apple Account 角色、適用協議、Bundle ID 可用性、App ID 與 HealthKit capability，再驗證已簽署成果。App record、Team、profile、Apple ID／SKU 尚待確認。 |
| REL-03 | **Blocked · 真機與裝置隱私** | 需要相容的 iPhone／Apple Watch、可用簽署與受控測試資料。保留七種 HealthKit（2026-12-10 起含步數、呼吸率與血氧飽和度）可見性、權限、同步、鎖定、備份及 App Switcher 的證據。見 [Phase 4 矩陣](23-phase4-verification.md)。 |
| REL-04 | **待執行 · UAT** | 核准 6 項任務、招募範圍與門檻。以合成 iPhone 測試 build 執行，更新結果並處理上架阻塞。見 [UAT 計畫](24-uat-plan.md)。 |
| REL-05 | **待擁有人確認 · 公開隱私與支援** | 確認營運者、客服及 Beta 聯絡、隱私聯絡、生效日期及回饋保存政策。批准公開政策與支援 HTTPS URL。加入易於找到的 App 內政策連結，再核對隱私標籤與最終 Xcode Privacy Report。 |
| REL-06 | **待核准素材 · 品牌、圖示、截圖** | 確認工作名稱、權利人與原創 App Icon，加入 iPhone target。Apple 平台規格以候選 build 擷取合成三頁，核對解析度及隱私。 |
| REL-07 | **待決 · App Store Connect 問卷及地區** | 依最後 build 完成年齡、export compliance、內容權利與 App Privacy 問卷。核准地區、iPhone 與其他平台相容性、EULA、手動發行及適用的地區資料。 |
| REL-08 | **待核准 · 上傳、送審、發布** | 依實際 TestFlight／App Review／發行階段取得擁有人核准。以 Apple 處理狀態、外測批准、App Review 意見及手動發行結果作為完成證據。 |

內部合成測試可作為 UAT 的一部分。先完成工具、帳號、signed Archive、內部冒煙及上傳核准，之後再依實際證據評估外部 Beta 與 App Review。公開發布前應解除真機、UAT、對外政策、素材及平台問卷等阻塞。任何真機延期均維持書面狀態。

## 核准清單

擁有人可在審查時一次確認以下決策，實際外部操作另循核准點：

1. 品牌與權利人、Apple Developer Team、Bundle ID、SKU、候選版號／build、部署下限及公開地區。
2. 客服、Beta 回饋、Review 與隱私聯絡資訊。政策生效日、保存期限、公開網址與 App 內呈現。
3. App Icon 與 iOS 截圖、素材擷取方式、內外部測試範圍、UAT 門檻及合規問卷。
4. 第一筆核准動作的範圍。建議先完成本機 Archive 與內部合成測試，再各自審查外測、正式送審與手動公開。

## 可重現的本機核對

```sh
plutil -lint -- mvp/iPhone/Info.plist mvp/iPhone/StressMonitor.entitlements \
  mvp/iPhone/PrivacyInfo.xcprivacy mvp/StressMonitor.xcodeproj/project.pbxproj
xmllint --noout mvp/StressMonitor.xcodeproj/xcshareddata/xcschemes/StressMonitor.xcscheme
swift build -c release --package-path mvp --scratch-path /tmp/stressmonitor-phase5
/tmp/stressmonitor-phase5/release/MVPUnitChecks
/tmp/stressmonitor-phase5/release/MVPChecks /tmp
python3 mvp/verification/privacy_audit.py
```

| 核對項目 | 實際結果 |
|---|---|
| App Store Connect 文案 | 名稱 13 字元、副標題 14 字元、推廣文字 46 字元、描述 318 字元、關鍵字 77 UTF-8 bytes。均低於 Apple 對應上限。Review Notes 草稿 345 字元。 |
| Xcode 專案及 Manifest | plist 與 scheme 結構通過。檢查到 iPhone target 的 Resources 只連結一份預期的 Privacy Manifest。實際 Archive 內資源與簽署仍待驗。 |
| macOS Release | 9／9 組 MVP 單元、10／10 組禁止網路的 MVP 整合、6／6 項原始碼／設定隱私檢查通過。 |
| iOS Archive | 嘗試未簽署的本機 Release Archive，`xcodebuild` 因 active developer directory 為 Command Line Tools 而中止。 |

公開的 App Store Connect 狀態、TestFlight 回饋及 App Review 結果目前待取得。
