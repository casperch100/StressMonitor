# 02 Welldo 競品分析

查閱日期 2026-12-05。Verified Fact 指已查得官方文件的公開說法或商品揭露，證據範圍限於所引頁面。版本、地區與帳號可能影響商店或實機行為。[來源清冊](19-references.md)

## Verified Fact

| 面向 | 公開資訊與證據 |
|---|---|
| 定位與價值 | Apple Watch 與 Apple Health 健康管理。將 HRV 等生理訊號整理成日間觀察與長期趨勢，另呈現睡眠、活動、恢復及 Body Battery。[官網](https://www.welldoapp.co/) |
| 功能 | iPhone、Watch App、Complications、錶面、通知、每日／週／月趨勢等是官方公開功能。完整適用版本依商店當期列表。[Help Center](https://www.welldoapp.co/support) · [台灣 App Store](https://apps.apple.com/tw/app/welldo-hrv-壓力即時監測-健康習慣-健康/id6756563847) |
| 單次 Real-Time Stress | 官方文章描述以最近心率資料與 HRV 比歷史基準，對外呈現百分比區間。方法文章稱由可用的 heartbeat 資料算 RMSSD，比個人 30 日基準，另有無法分類狀態。更新文章說明資料品質與活動會影響更新，初期可能需數日。[單次說明](https://www.welldoapp.co/helparticles/what-is-real-time-stress%3F) · [方法](https://www.welldoapp.co/helparticles/how-welldo-measures-your-stress%3F) · [更新說明](https://www.welldoapp.co/helparticles/real-time-stress-data-not-updating) |
| 每日 Daily Stress | 官方說明取 Apple Health 的近 30 天 HRV 與 RHR，將今天數值與各自個人基準比較並考慮近期變異；資料不足文章舉例當日 HRV 少於兩筆或 RHR 不足。這些是競品口徑，只有其公開文件能支撐。[每日說明](https://www.welldoapp.co/helparticles/what-is-a-daily-stress-score%3F) · [資料不足](https://www.welldoapp.co/helparticles/why-do-you-see-%22insufficient-data%22%3F) |
| 採樣與同步 | 官方不同文章分別描述 2–5 小時及 2–4 小時的典型間隔；手動量測說明提及 Apple Health 所顯示的 SDNN。單次方法文的五級包含無法分類，單次指標文另用四個百分比區間；各說明並未交代完整對應。支援文件稱兩裝置可同步個人標準，短暫失步時同一 HRV 可能得到不同解讀。頻率是競品描述，Apple 裝置與 API 行為須獨立驗證。[採樣說明](https://www.welldoapp.co/helparticles/how-often-is-my-hrv-measured%3F) · [跨裝置](https://www.welldoapp.co/helparticles/why-do-my-apple-watch-and-iphone-show-different-stress-levels%3F) |
| 隱私聲明 | 官網對健康資料主張本機保存，亦有廣泛的無伺服器與第三方文案。2025-11-25 政策另稱健康／洞察本機留存，列 Amplitude、Firebase、Crashlytics、OneSignal、RevenueCat 處理技術或使用資料。台灣 App Store 開發者標籤列識別碼可用於追蹤，也列健康／健身資料可能作為未連結資料收集。這些揭露的範圍與措辭不同。[官網](https://www.welldoapp.co/) · [隱私政策](https://www.welldoapp.co/privacy-policy) · [台灣 App Store](https://apps.apple.com/tw/app/welldo-hrv-壓力即時監測-健康習慣-健康/id6756563847) |
| 變現 | 台灣商店列免費下載及 Pro 週、月、年商品與 Lifetime 商品。屬免費入口搭配訂閱與一次性商品的公開呈現，實際交易條款與價格依商店。沒有足夠公開證據列出所有免費／Pro 功能對照。[台灣 App Store](https://apps.apple.com/tw/app/welldo-hrv-壓力即時監測-健康習慣-健康/id6756563847) |

## Inference

公開說明支持一個概念流程：Watch 產生生理資料 → Apple Health 提供資料 → 建立個人基準 → 進行單次與每日解讀 → iPhone／Watch 顯示。描述中的跨裝置一致性暗示存在某種基準同步或版本對齊。第三方服務名單顯示產品可能有與健康分析分開的營運功能。此處是從公開說法推導，未觀測二進位、網路流量或程式碼。

## Unknown

- Heartbeat 讀取 API、清洗、視窗長度、Apple SDNN 與自算 RMSSD 的具體用法、每日 HRV 的確切種類、權重、去偏差、基準統計、分數映射及完整缺值策略。
- 裝置分工、同步協定、資料庫、加密層、版本控制、產品實際網路行為及政策與商店揭露的具體資料欄位。
- 當期免費／Pro 功能矩陣、試用期限與地區實際購買行為。原型與定價無須推定這些資訊。

## Design Proposal

保留「最新可用觀察、可解釋原因、缺口可見」的使用者價值。StressMonitor 採 iPhone 本機分析、讀取最小 HealthKit 類型、獨立基準、依測量時間呈現資料、依驗證結果決定是否提供 0–100。MVP 免費；第三方 SDK、跨裝置 App 同步與付費機制列為範圍外或後續規劃。分數區間、文案、圖示、畫面與品牌自行設計。
