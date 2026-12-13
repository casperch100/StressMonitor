# ADR-009 · 真實 SDNN 的情境判定（草稿）

**狀態**　部分決定：擁有人 2026-12-11 於對話選擇方案 D（維持現狀，先取證）；A、B、C 待證據後再決定（審查 M1）。本文件不改程式，也不新增任何演算法參數。**追溯**　RQ-007、RQ-008、RQ-013（情境）；BR-05、BR-07、BR-13；PARAM-05；SPK-06；DEC-04、DEC-06。**關聯**　[ADR-002](ADR-002-score-gate.md)、[ADR-006](ADR-006-range-gauge.md)。

## 背景：為什麼真實資料目前一律不比較

- HealthKit adapter 把每筆真實樣本的情境設為 `unknown`；只有心率在 metadata 標示「活動中」時才設為 `active`。SDNN 樣本永遠是 `unknown`，而心率的「靜止」（sedentary）也沒有被讀出（`HealthKitProvider.swift` 的 `normalize`）。
- 評估依 BR-07 的順序先判斷情境：`unknown` 直接回傳 contextExcluded，畫面顯示「這筆先不拿來比較」（2026-12-13 前為「這筆量測暫不比較」）（`Analysis.swift:33`）。
- 這是正確遵守 BR-13「未知情境不能默認靜息」的結果，不是程式錯誤。但後果是：**即使核准了真實資料的基準政策（DEC-06、W1），比較也不會生效**。範圍儀表、相對平常的狀態，目前只在合成示範中出現。
- 另一個相關限制：比較分組要求 `Profile` 完全相同，其中 `protocolID` 包含裝置型號與軟體版本。watchOS 一更新就會開啟新的比較組、基準重新累積。這屬於 PARAM-05「來源／OS／protocol 相容」尚未決定的部分。

## 已知的外部事實

- Apple 文件：心率樣本的 `HKHeartRateMotionContext.sedentary` 代表**量測前使用者已靜止至少 5 分鐘**；`.active` 代表量測時在移動；`.notSet` 與沒有這個 metadata 相同，代表無法判斷。[Apple：HKHeartRateMotionContext](https://developer.apple.com/documentation/healthkit/hkheartratemotioncontext)、[sedentary](https://developer.apple.com/documentation/healthkit/hkheartratemotioncontext/sedentary)、[notSet](https://developer.apple.com/documentation/healthkit/hkheartratemotioncontext/notset)。這個 5 分鐘是 Apple 的定義，不是本專案發明的閾值。
- SDNN 樣本本身：我沒有找到 Apple 官方文件說明背景 HRV 在什麼條件下量測。二手資料描述為「使用者靜止時於背景量測」，以及完成 Breathe／Mindfulness 練習時量測，但細節彼此不一致，也有人指出觸發條件不明。[biologyinsights](https://biologyinsights.com/how-to-measure-hrv-on-apple-watch-and-what-it-means/)、[iMore](https://www.imore.com/how-measure-heart-rate-variability-hrv-your-apple-watch)、[Marco Alt](https://medium.com/@marco_alt/on-heart-rate-variability-and-the-apple-watch-24f50e8e7bc0)。**不能把二手描述當成「SDNN 都是靜息量測」的證據。**
- 驗證研究（尚未閱讀結論，列為待讀）：[Hernando 等，2018](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC6111985/)、[Series 6 與實驗室量測比較，2025](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12031371/)。

## 方案

| 方案 | 做法 | 優點 | 風險與需要的證據 | 規格變更 |
|---|---|---|---|---|
| **A. 以同時段心率的靜止情境判定** | 讀出心率的 `sedentary`；SDNN 樣本的量測區間內（或其起點之前）有 `sedentary` 的心率樣本，且沒有 `active` 的心率樣本時，判定為 `rest`；其餘維持 `unknown` | 用 Apple 定義的「靜止至少 5 分鐘」，不自創閾值；符合 BR-13 | 需要真機證據：SDNN 量測期間是否真的有心率樣本、`sedentary` 出現的比例；「區間內或之前多久」若需要時間窗，就是新參數，要經核准 | BR-13 補充判定規則；DC-03／DC-05 加情境來源；PARAM-05；新測試 |
| **B. 建立獨立的「情境未知」比較組** | `unknown` 的 SDNN 只和 `unknown` 的歷史比較，畫面明示「量測情境不明，可能包含活動後的量測」 | 不需要判定情境，可最快讓真實資料出現比較 | BR-13 要求「經研究證明可比」才可建立；混入活動後量測會讓範圍變寬、比較意義下降；需要研究證據與限制文案 UAT | BR-13 的研究條件、DC-05、文案、ADR-006 的儀表限制 |
| **C. 只用 Mindfulness／Breathe 期間的 SDNN** | 只有與正念練習時段重疊的 SDNN 才判定為 `rest` | 情境最明確 | 需要讀取正念時段（新的 HealthKit 類型）；樣本會很少，可能長期不足以建立基準 | 新讀取類型、BR-01、隱私文件、ADR |
| **D. 維持現狀，先取證** | 真實資料繼續不比較；先依 SPK-06 在自己的裝置上記錄情境分布，再選 A、B 或 C | 不冒誤判風險；不改規則 | 真實使用者在取證期間看不到個人比較；取證需要能簽署 HealthKit 的真機（目前 TestFlight Blocked，可先試免費 Apple ID） | 無 |

另外，不論選哪個方案，都要另外決定 `protocolID` 是否包含軟體版本（PARAM-05）。建議改成「裝置型號相同即可比較、版本只記錄不分組」，但這也需要證據：跨版本的 SDNN 分布是否一致。

## 建議

1. **先採 D，並立即開始取證**（SPK-06）。在你自己的 iPhone 與 Watch 上，以本機統計記錄約 2–4 週（流程見 [30 SDNN 情境取證](../30-sdnn-context-evidence.md)）：每筆 SDNN 的量測區間內是否有心率樣本、其情境是 `sedentary`／`active`／未設定的比例、與運動或正念時段的重疊比例、跨 watchOS 版本的筆數。統計結果屬於衍生健康資料，只留在你的裝置與你本機，不進 Git、不放進 issue 或截圖；ADR 只記錄你判讀後的結論類別（AGENTS.md）。
2. **證據支持時採 A**：它用 Apple 自己的「靜止」定義，最符合 BR-13，也不需要建立可比性研究。若 SDNN 期間幾乎沒有心率樣本，A 不可行，再評估 B 或 C。
3. **B 只當備案**：它需要研究證明可比，而且會降低比較的意義，要搭配 UAT 驗證限制文案。
4. W1（真實資料基準政策）排在本 ADR 決定之後，否則核准的參數不會生效。

## 需要你決定

| 編號 | 問題 | 建議 |
|---|---|---|
| D-M1-1 | 先採 D 並取證，還是直接選 A、B 或 C？ | **已決定（2026-12-11）：先採 D 並取證** |
| D-M1-2 | 同意在自己的裝置上以本機統計取證（DEC-04）？結果只留在裝置與本機，不進 Git | 選 D 時已表示要取證；裝置、簽署與取證期間見 [30](../30-sdnn-context-evidence.md) |
| D-M1-3 | `protocolID` 是否要排除軟體版本（PARAM-05）？ | 取證後再決定 |
| D-M1-4 | 若取證後選 A，判定是否只看 SDNN 量測區間內的心率，不加額外時間窗？ | 是；若需要時間窗，另立參數並核准 |

## 後果

- 採 D：使用者在取證期間仍看不到真實資料的比較；文件與 UAT 要明說這是設計狀態。
- 採 A：HealthKit adapter 要讀出 `sedentary`；評估前需要一個把心率情境對應到 SDNN 的純函式（可完整單元測試）；既有歷史需要重算並產生新版本（BR-06、BR-17）。
- 採 B 或 C：見上表的規格變更；C 還要新增讀取類型與隱私文件。

## 重新評估條件

取得 2–4 週的真機統計；Apple 發布 SDNN 量測條件的官方說明；或 UAT 顯示使用者誤讀「暫不比較」。
