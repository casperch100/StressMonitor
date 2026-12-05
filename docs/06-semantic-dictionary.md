# 06 領域語意字典

| SNA ID | 詞彙 | 定義與使用界線 |
|---|---|---|
| BA01 | User | 裝置操作者與自身健康資料的授權者。MVP 用本機 App 沙盒代表一個人的資料。 |
| DO01 | Health Sample | 一次具來源與測量時間的觀察。匯入時間與測量時間各有用途。 |
| DO02 | HRV SDNN | 合格 NN 間隔的標準差，ms。Apple Health 提供量值。HRV 表示心跳間隔變異性；多種生理與環境因素都會改變 HRV。 |
| DO03 | Heart Rate（HR） | 心跳頻率，bpm。需附測量時間；與 HRV 量測時點可不同。 |
| DO04 | Resting Heart Rate（RHR） | Apple Health 提供的靜息情境彙整估計，bpm。與單次 HR 各自保留。 |
| DO05 | Heartbeat Series | 一個樣本期間內的 beat offsets（秒）與 gap flags。時間戳可推導連續區段的間隔；間隔是否能當合格 NN 仍需品質規則。 |
| DO06 | HRV RMSSD | 相鄰合格 NN 間隔差的均方根，ms。強調短期變異。保持 SDNN 與 RMSSD 的來源、情境與基準分離。 |
| DO07 | Data Quality | 對資料的格式、來源、情境、缺口及評估資格的判定。演算法準確率須以獨立研究驗證。 |
| DO08 | Personal Baseline | 在一致量測條件下，此人的合格歷史參考分布及有效期間。對比意義限於個人與相容量測情境。 |
| DO09 | Stress Assessment | 以合格量測與基準形成的生理負荷觀察、狀態、理由及版本證據。可只提供 HRV 個人比較。 |
| DO10 | Stress Score | 可選的 0–100 相對生理負荷估算指標。只有核准版本可產生。0 有有效值語意，null 表示未產生。 |
| DO11 | Stress Insight | 描述量測值、比較方向、資料限制及可執行的中性提示。 |
| DO12 | Assessment Status | 評估當下的資料可用、有效期和資格表示，見 DC-05。 |
| DO13 | Stress Trend | 依測量時間排列的不連續觀察與涵蓋範圍。可展示合格 HRV 量值；未量到的時間維持空白。 |
| DO14 | Settings Snapshot | 本機基準摘要、最後查詢可用性、產品與規格版本及隱私偏好。 |

**生理與心理。** 生理壓力在本專案泛指身體對負荷的可觀察變化。心理壓力涵蓋主觀感受、認知評估及社會情境。現有生理量值可支持觀察與比較，心理狀態及原因需要其他證據。

**最新與連續。** 最新評估以 App 可見的樣本為起點。Apple Watch 記錄及同步可能不規則；Today 顯示測量時間與時效狀態，圖表也保留間隔。
