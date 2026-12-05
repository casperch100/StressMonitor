# 21 Phase 2 演算法 POC

Phase 1 已通過審查，iPhone／Apple Watch 真機驗證維持 **Blocked**。本階段完成 Python reference、Pure Swift POC 及跨語言合成驗證。**0–100 分數保持關閉，所有結果為 `score: null`。** 目前停在 Phase 2 審查點。

## 模型與證據

| 模型 | Phase 2 驗證 | 本階段決策 |
|---|---|---|
| M01 · SDNN＋Personal Baseline | 22 個案例。用合成的 SDNN 量值（ms）驗證 28／30 日回看、分位帶、缺失與過期狀態、個人／來源／情境隔離及時間留出。 | 第一個候選。兩個窗口均提供可驗算結果。適用窗口、有效涵蓋及穩定性待批准研究及裝置證據。 |
| M02 · RMSSD＋Personal Baseline | 9 個案例。使用預先標為合格的 Synthetic NN 間隔（整數 ms）。只在同段內計算相鄰平方差，按有效相鄰對加權。基準獨立於 SDNN。 | 平行候選。真機無可用 NN 證據時，保持停用並評估 M01；原始來源能否支持此方法仍待取證。 |
| M03 · Baevsky Stress Index | 6 個案例。只算單段 raw SI，驗證 bin、同高 ties、零變異、段數及輸入不足。 | 揭示對直方圖選擇的敏感度。輸出獨立的 `rawSI` 作研究對照。 |
| M04 · HRV／HR Composite | 已保留研究設計與採用條件。目標裝置、同時段個人 HR／HRV 與校準證據待取得。 | 延後至可對齊資料及權重驗證獲准。 |

### 可手算的對照

| 案例 | 輸入與結果 |
|---|---|
| 同一筆 M01 SDNN 25 ms，兩個歷史窗口 | 28 日用 4 筆，得到 17.5／25／32.5 ms。30 日用 6 筆，得到 22.5／35／47.5 ms。這組資料的比較結果均為 within，參考範圍會隨窗口改變。 |
| M01 回放與補算 | 晚到的歷史樣本在原快照不可見。使用較晚截止點回顧補算時，28 日分位帶變為 20／30／40 ms，保留新的計算與快照時間。 |
| M02 有 gap | `[750,1000]` 與 `[1000,1000,1000]` 各自取差，總共三對。`sqrt(62500 / 3) = 144.337567… ms`，基準仍由 RMSSD 取得。單一間隔或相鄰對不足時比較留空。 |
| M03 同一組 NN | `[800,805,850,855] ms` 在 50 ms bin 下，原點 0 ms 的 raw SI 約 550.964，原點 25 ms 約 568.182。兩者均以最低索引處理同高 modal bins。 |

## POC 契約與可重現性

- Python 與 Swift 分開實作計算，共用版本化 `fixtures.json` 及事先列出的期望結果。`synthetic: true` 和 schema version 是輸入前提。研究入口只收本機檔案或 stdin，無第三方依賴，不讀 HealthKit。
- 每項結果帶 spec 版本、fixture 版本、policy ID、量測結束時間、首見時間、計算時間、快照截止點、採用的歷史 ID、有效日數及理由。M01／M02 實驗結果標為 `comparisonOnly`，M03 標為 `researchIndexOnly`。缺少的觀察、比較、基準與分數以 null 表達。
- 研究日期採 Unix seconds 與 UTC 日曆。歷史按量測結束時間選 `[target.startAt − lookbackDays × 86400, target.startAt)`，同時要求首見時間 ≤ 固定快照截止點。重複 ID 只取一次，候選按結束時間與 ID 排序。UTC 與固定秒數是合成測試界線，產品日曆／時區政策仍依 DC-04、BR-05。
- M01／M02 使用相同人的同來源組、情境、測量方法和時間窗分組。資料類別分開計算，同時測試活動、未知情境和未知來源。固定 UTC 日數與每筆等權重只用於 fixture 驗算。
- POC 的分位帶採 `q × (n−1)` 線性插值，含中位數。測量落在帶的兩端視為 within。分位帶零寬時保留研究摘要與理由，方向比較留空。M03 以 modal bin 中點換秒，使用百分比眾數比例及 NN 範圍（秒）計算 `AMo / (2 × Mo × MxDMn)`。Kubios 另有以 median 代表 Mo、移除低頻 trend 與取平方根的變體。[Kubios 方法說明](https://www.kubios.com/blog/hrv-analysis-methods/)

### 執行

在 Repository 根目錄使用 Python 3 與 Swift 6。這次環境為 Python 3.9.6、Swift 6.3.3／macOS 26.6.2。Swift 測試不依賴 XCTest 或 iOS SDK。

```sh
swift build --package-path spikes/StressAlgorithmPOC \
  --scratch-path /tmp/stressmonitor-phase2
python3 spikes/StressAlgorithmPOC/compare.py \
  /tmp/stressmonitor-phase2/debug/StressAlgorithmPOC

swift build -c release --package-path spikes/StressAlgorithmPOC \
  --scratch-path /tmp/stressmonitor-phase2
python3 spikes/StressAlgorithmPOC/compare.py \
  /tmp/stressmonitor-phase2/release/StressAlgorithmPOC
```

驗證器對兩份輸出各自檢查 fixture 預期，再比對完整結構。**Debug 與 Release 各為 37／37 通過。**浮點數公差為 abs `1e-9`、rel `1e-12`，僅作跨語言驗算。也檢查兩次重跑是否一致、非合成輸入是否被拒絕，以及所有結果的 `score` 是否存在且為 null。合成資料符合性屬工程證據。

## 科學限制與待核准事項

HRV 會隨呼吸、姿勢、活動、日夜、感測誤差與心律變化。群體研究的關聯、指標的算術正確及合成結果一致，均無法驗證個人壓力估算。M02 使用的合格 NN 是合成測試前提。真實 Apple Watch 時間序列仍須驗證正常心跳篩選、缺口與可用窗口。M03 對 bin、極值與測量期間敏感，缺乏可轉用於本產品的通用尺度。WESAD 未進入此 POC。作者條件限有署名的科學非商業使用。[Kim 等人文獻回顧](https://pubmed.ncbi.nlm.nih.gov/29486547/) · [Shaffer 與 Ginsberg](https://www.frontiersin.org/journals/public-health/articles/10.3389/fpubh.2017.00258/full) · [Apple SDNN 定義](https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/heartratevariabilitysdnn) · [WESAD 作者條款](https://ubi29.informatik.uni-siegen.de/usi/data_wesad.html)

| 待決 ID | 待核准的政策與取證 |
|---|---|
| PARAM-01／02 | 28 或 30 日及使用者日曆分組，最低筆數／天數、同日取樣權重、分位帶 estimator、同值及零寬處理。fixture 用 4 筆、3 天及 25／75 分位，只用於人工驗算。 |
| PARAM-03／05 | freshness、跨來源／跨版本相容，呼吸、活動後、睡眠、靜息、未知情境及日段策略。fixture 的 7,200 秒及嚴格 rest 選擇需另行驗證。 |
| PARAM-04 | M02 的 NN 辨識、artifact、最短可用段、相鄰對最低量、多段合併與 gap 上限。fixture 的兩對為測試設定。M03 的 bin 與原點、ties、代表值、最少間隔與變體仍限研究。 |
| PARAM-06 | 0–100 映射、發布門檻及可解讀性。這次 PoC 沒有加入百分位映射，分數維持 null。 |
| PARAM-07／08 | 受試者／測次數、量測與參考設備配對、偏差與一致性接受門檻、時效與拒絕率、UAT、HR／RHR 對時及每日聚合。 |

## 追溯與退出狀態

- RQ-006–011、RQ-015、RQ-017 對應 BR-03–11、BR-13、DC-03–05 及 TC-006–011、TC-015、TC-017。上述產品測試仍依 Phase 資格執行。本頁記錄 P2-01～P2-37 的合成證據。
- **Implemented／Tested** 為研究 POC 與共用 Synthetic Fixtures。**Verified** 為跨語言輸出、預期算術、品質分支與分數閘門。**Blocked** 為 iOS 真機、實際資料可用量與 Apple Watch／ECG 對照。使用者及科學效力的 **Validated** 仍待取證。
- Phase 2 建議審查 M01 的優先次序、M02 的真機啟用條件、產品基準政策及降級行為。受限期間計分關閉，研究資料與產物維持本機。
