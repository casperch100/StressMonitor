# App Store Connect 上架欄位稿

繁體中文主語言候選為 Traditional Chinese。以 iPhone、免費、Health & Fitness 為首發提案。名稱與地區等選擇待擁有人確認。以下文字以目前的合成示範與一般健康功能為準，待對照最後候選 build。

## App Information

| 欄位 | 草稿／狀態 |
|---|---|
| Platform | iOS，現有 target 為 iPhone。其他相容性依上傳 build 及 App Store Connect 設定核對。 |
| Name | StressMonitor，工作名稱。需核對名稱可用性及品牌擁有人。 |
| Subtitle | 查看 HRV 與七天量測趨勢 |
| Primary Language | Traditional Chinese，候選。 |
| Bundle ID | `com.casperch100.StressMonitor`，目前專案值，待 Team／App ID 核驗。 |
| SKU | `stressmonitor-ios`，本機提案，待確認唯一與留存規則。 |
| Primary Category | Health & Fitness，候選。 |
| Version／Build | `0.3.0 (1)`，目前專案值，依實際 Archive 與上傳紀錄確認。 |
| Pricing／Availability | 免費。首發地區待核准，可先審查台灣。核對 Apple silicon Mac／Apple Vision Pro 相容性與地區開關。若選 EU，另確認適用的 DSA trader 資料。 |
| Age Rating | 待依最終版本填答 App Store Connect 問卷。以一般健康內容評估 Health or Wellness Topics。核對醫療或治療資訊、無廣告、無帳號及無不受限網頁存取的實際功能；評級由 Apple 欄位結果決定。 |
| Content Rights／EULA | 核對名稱、文字、圖示與螢幕圖權利。可先比較 Apple 標準 EULA 是否適用，待擁有人確認。 |
| Copyright | 【年份及權利人正式名稱】 |
| Support URL | 【可公開存取的 HTTPS 客服頁】。草稿見 [支援頁](06-support-draft.md)。 |
| Privacy Policy URL | 【公開 HTTPS 隱私政策】。同一頁需在 App 內易於找到。草稿見 [隱私政策](03-privacy-policy.md)。 |
| Privacy Choices URL | 選填，待決定是否連至說明本機刪除與聯絡方式的頁面。 |
| Marketing URL | 選填，首發可留空。 |
| App Review Contact | 【核准的姓名、email、電話】。放在 App Store Connect 欄位。 |
| Release Option | 建議 Manually release this version。待審查核准。 |

Apple 文件所列欄位限制包括名稱 30 字元、副標題 30 字元、推廣文字 170 字元、描述 4,000 字元及關鍵字最多 100 bytes。[App Information](https://developer.apple.com/help/app-store-connect/reference/app-information/app-information/) · [平台版本欄位](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information) · [年齡問卷](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating) · [手動發行](https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/select-an-app-store-version-release-option/) · [EU DSA](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements)

## 推廣文字

```text
從最近的 HRV 一筆到近七天趨勢，查看量測時間、資料缺口與本機設定。開啟即可使用合成示範。
```

## 描述

```text
StressMonitor 是一款在 iPhone 上查看心率變異性（HRV）與量測趨勢的工具。

在「今日」查看最近一筆 HRV、測量時間及資料狀態，並可分開查看心率與靜息心率。
在「趨勢」查看今日與近七天的 HRV 量測點，辨識沒有可用資料的日期。
在「設定」查看資料來源、隱私與方法說明，暫停匯入，或清除 App 的本機紀錄。

App 開啟即提供合成示範。你可以在設定選擇連結 Apple 健康，並依個別資料類型控制存取。示範模式可體驗個人參考比較。Apple 健康模式顯示可讀的量測與限制，取樣和同步時間可能不同。0–100 分數目前停用。

量測在裝置上處理。本 App 提供一般健康資訊，請勿依畫面進行疾病診斷或醫療決策。
```

## 關鍵字

```text
心率變異,健康量測,靜息心率,生理趨勢,量測紀錄,個人參考
```

## 版本說明

首次上架依介面是否要求填寫。候選文字為「初版提供今日量測、七天趨勢、合成示範與本機資料控制。」若 App Store Connect 對首版不顯示該欄，可留空。

## App Review Notes

```text
App 開啟預設為合成示範，無須帳號或健康權限即可審查。

1. 開啟「今日」，查看示範 HRV、個人參考、測量時間、HR 與 RHR。
2. 開啟「趨勢」，查看近七天及無資料日期，展開量測清單或歷史觀察。
3. 開啟「設定」，檢視資料來源及本機控制。可暫停匯入、清除本機紀錄並恢復。
4. 如需驗證 Apple 健康路徑，於相容 iPhone 的「設定」選「切換至 Apple 健康」，再選「請求 Apple 健康讀取權限」。只有使用者選擇的可讀資料才會當作可見結果，無樣本時可切回示範。

健康資料在 iPhone 本機處理。App 為唯讀整合。Apple 健康模式顯示原始量測與限制，個人參考比較在示範模式，0–100 分數維持關閉。App 提供一般健康資訊，無帳號、廣告或付費入口。
```

重要：此稿待與已簽署的 iPhone 候選 build 實際比對。Apple 可能需要協助驗證 Apple 健康路徑，依當時要求提供可重現裝置配置及合成取證方式。[App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) · [送審方式](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-app/)

## 素材製作順序

1. App Icon 需由擁有人確認原創品牌，加入 iPhone target。再檢查 Archive 內建置後的 Asset Catalog 與 App Store icon 預覽。
2. 擷取實際 iOS 候選 build 的合成頁面。排序為今日、七天趨勢、設定。選擇 Apple 目前的 iPhone large display 槽位及相應原生像素，依實際上架相容性核對其他槽位。保留合成標示，展示真實介面與資料缺口。
3. 截圖檢查繁中、時間格式、無真實健康資料、無可識別資訊、無 0–100 分數。首發 App Preview 選填。iPhone 素材目前待建置及取證。

[App Icon](https://developer.apple.com/help/app-store-connect/manage-app-information/add-an-app-icon/) · [截圖規格](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/)
