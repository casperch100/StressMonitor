# 送審與發布檢查清單

以 [Phase 5 阻塞矩陣](../25-phase5-release-readiness.md) 為索引。填入證據的版本、日期與核准紀錄。上傳、送審及公開發布為各自的核准點。

## A. 送上 TestFlight 前

- [x] 整理 App Store Connect、Beta 與 Review Notes 草稿。[欄位稿](02-app-store-connect.md) · [TestFlight](01-testflight.md)
- [x] 準備唯讀 HealthKit 設定、iPhone target 的 Privacy Manifest、合成資料重現步驟及隱私盤點。[App Privacy](04-app-privacy-disclosure.md)
- [ ] 核定 Bundle ID、App ID capability、發行 Team、有效 Apple Developer Program 會員資格及具存取權的 App Store Connect 角色。完成適用協議及 app record。
- [ ] 確認 Xcode 26 或更新版本與可用 iOS 26 或更新 SDK，以目前 Apple 平台要求為準，並透過 iPhone Simulator 或安全合成路徑完成冒煙。
- [ ] 用 Release 產出實際 signed Archive，驗證內建 App Icon、版號、bundle、Entitlements、Privacy Manifest 與 Xcode Privacy Report。保留 Archive、dSYM、build、commit 與驗證結果的關聯。
- [ ] 由擁有人核對 Export Compliance。原始碼使用 Apple OS 的檔案保護，未識別第三方或自有加密演算法。依最終 binary、使用方式及地區完成適用問卷與文件。Apple 表列僅使用其 OS 內加密可不提供 App Store Connect 文件。決策核准前保留 `ITSAppUsesNonExemptEncryption` 目前的未設定狀態。[出口合規概觀](https://developer.apple.com/help/app-store-connect/manage-app-information/overview-of-export-compliance/) · [加密文件分級](https://developer.apple.com/help/app-store-connect/reference/app-information/export-compliance-documentation-for-encryption/)
- [ ] 批准實際上傳及內部測試對象，備妥 Beta 回饋信箱及收集處理規則。若用 `TestFlight Internal Only`，規劃可另送外部或正式審查的候選 build。[內部測試](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers/)

### 本機 Archive 取證草稿

在完整 Xcode 已可用且簽署已核准後，從 Repository 根目錄執行。此步驟產出本機 Archive。實際上傳採另外的人工核准。

```sh
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-version
xcodebuild -project mvp/StressMonitor.xcodeproj -scheme StressMonitor \
  -configuration Release -destination 'generic/platform=iOS' \
  -archivePath /tmp/StressMonitor.xcarchive archive
app="/tmp/StressMonitor.xcarchive/Products/Applications/StressMonitor.app"
plutil -lint -- "$app/Info.plist" "$app/PrivacyInfo.xcprivacy"
codesign --verify --strict "$app"
codesign -d --entitlements :- "$app"
```

可從 Xcode Organizer 執行 Archive Validation 與產生 Privacy Report。報告與簽署證據留在核准的本機或成果管道。不得提交私鑰、signing profiles 或真實健康資料至 GitHub。[Apple SDK 要求](https://developer.apple.com/support/upcoming-requirements/) · [Manifest 文件](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files)

## B. App Review 前

- [ ] 完成 [Phase 4 真機矩陣](../23-phase4-verification.md)、[UAT 計畫](../24-uat-plan.md) 與隱私實測。以實際 Release 候選核對 HealthKit 授權、可用性、鎖定、清除、備份排除與 App Switcher。真機驗證目前 Blocked，UAT 待執行。
- [ ] 確認 0–100 分數維持關閉。描述、宣傳、測試資訊及截圖只呈現候選 build 可驗證的功能。對照 App Review Guidelines 2.1、2.3、1.4、5.1.1 與 5.1.3。
- [ ] 確認公開 HTTPS Support URL 與 Privacy Policy URL 實際可存取。核對客服可收件、隱私條款生效、政策連結可在 Settings 找到。以最後 Archive 與營運行為核定 App Privacy 問卷。
- [ ] 填好主語言、名稱、副標題、描述、關鍵字、分類、權利、年齡問卷、價格、地區、支援、Review 聯絡與適用的合規欄位。
- [ ] 預檢 App Icon、實機或 Simulator 擷取的 iPhone 截圖、解析度、顯示的功能、繁中與可讀性。畫面只用 Synthetic Fixtures。
- [ ] 確認待審 build 的 bundle ID、版本、build number、export compliance 與品牌。依 [Review Notes](02-app-store-connect.md#app-review-notes) 實走審查路徑，並確認待回應聯絡人。
- [ ] 擁有人核准送審。預檢 App Store Connect draft、選取對應 build、確認發行選項後，才執行 Add for Review 及實際 Submit for Review。[App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) · [提交 App](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-app/)

## C. 公開發行前與首發後

- [ ] 擁有人核准公開發行與首發地區。採建議的手動發行時，確認已核准且處於 Pending Developer Release，再執行發布。
- [ ] 發行後核對商店圖文、價格、支援及隱私連結、實際可取得地區與上架 build。
- [ ] 保留版本與回饋入口。若出現資料錯誤、隱私事故或關鍵崩潰，記錄事件與範圍，評估停止分發或提交修正版，由擁有人確認對外處置。

[Apple 手動發行選項](https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/select-an-app-store-version-release-option/)
