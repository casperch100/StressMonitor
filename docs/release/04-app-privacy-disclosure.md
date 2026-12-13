# App Privacy／Manifest 填答工作稿

核對日期為 2026-12-06。這份對照針對目前 MVP 原始碼與 iPhone 專案。App Store Connect 答案須用最後的 signed Archive、營運方式與平台回饋事實確認。

Apple 的 App Privacy 問卷將「只在裝置上處理」與「傳出裝置供開發者或第三方存取」區分看待。目前可提案為 `Data Not Collected`，前提是 Release build、依賴及營運管道均無應揭露的收集。若收到客服或 TestFlight 回饋、診斷等資料，應按實際接收方式及 Apple 可選揭露條件逐項判定。這個提案不替代公開隱私政策。[Apple App Privacy Details](https://developer.apple.com/app-store/app-privacy-details/) · [App Store Connect 隱私管理](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/)

| 項目 | 目前證據 | 待確認的 App Store Connect 分類 |
|---|---|---|
| Health & Fitness | HealthKit 唯讀八類（含今日步數、呼吸率、血氧飽和度與睡眠）。必要量測、來源、時間、歷史和序列摘要在本機；使用者輸入的感受只存本機；今日摘要只送到使用者配對的 Apple Watch。 | 預填僅裝置端處理。若任何從健康資料推導的資訊傳出裝置，重判為相應資料類型、用途及關聯。 |
| Contact Info／User Content | App 無註冊、登入或內建客服收集。候選支援頁提供使用者主動聯絡。 | 營運者確認客服信箱是否接收聯絡與內容、保存期限、Apple optional disclosure 條件是否全部成立。 |
| Diagnostics／Usage Data | App 無自建崩潰回報、產品分析 SDK 或日誌傳送。TestFlight 會依實際使用途徑提供回饋資訊。 | 區分 Apple 自行處理的平台資料和開發者可存取的收集，確定最終回答。 |
| Identifiers／Tracking | App 無廣告、ATT、IDFA、跨公司追蹤或第三方 SDK。 | 目前提案不追蹤、不填追蹤網域。 |
| Sharing／Deletion | 本機兩來源分開，Settings 支援清除與暫停，原始健康資料由 Apple 健康管理。 | 可選 Privacy Choices URL 連至已核准的說明。iOS 的 Data Protection、備份排除及 App Switcher 需裝置證據。 |

## 包裝用 Privacy Manifest

`mvp/iPhone/PrivacyInfo.xcprivacy` 已連到 iPhone target 的 Resources。依目前原始碼，`NSPrivacyTracking` 為 false，收集類型與 required-reason API 清單為空。HealthKit 權限用途仍由 `Info.plist` 與 entitlement 表達。App Privacy 問卷、公開政策及 Manifest 分別依 Apple 所定用途確認。

初步原始碼盤點未見 Apple 列出的檔案時間戳、系統啟動時間、磁碟容量、鍵盤種類或 UserDefaults API 呼叫。Foundation 列入檢查的相關使用為讀寫 App 自有 JSON、排除備份屬性及檔案保護。候選 archive 仍要使用 Xcode 的 Privacy Report 檢查 binary 與 bundled manifests，並依 Apple 上傳驗證結果修訂。發布前核對是否新增任何追蹤服務、依賴、API 或營運收集途徑。[Manifest 說明](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files) · [Required Reason API 說明](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api)

## 找得到的隱私政策

Apple 要求一份易於存取的政策連結，出現在 App 內與 App Store Connect。現有 Settings 有本機資料與隱私摘要。需核准 [隱私政策草稿](03-privacy-policy.md) 並提供公開 HTTPS 網址，再加入 Settings 連結及驗證開啟。連結應以固定網址開啟，無健康資料或裝置識別碼參數。這是正式送審前阻塞項目。[App Review Guidelines 5.1.1](https://developer.apple.com/app-store/review/guidelines/#privacy)
