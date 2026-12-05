# 07 領域模型

單一有界情境是「生理訊號觀察」。HealthKit 介接層負責來源正規化，不把平台物件直接交給 Domain。圖示為概念實體與值物件，精確型別見 [契約](08-data-contracts.md)。

```mermaid
classDiagram
    class HealthSample
    class HeartbeatSeries
    class MeasurementKey
    class QualityReport
    class PersonalBaseline
    class StressAssessment
    class StressInsight
    class AssessmentStatus
    class StressTrend
    class AlgorithmSpec
    HealthSample --> MeasurementKey
    HeartbeatSeries --> MeasurementKey
    HealthSample --> QualityReport
    HeartbeatSeries --> QualityReport
    PersonalBaseline --> MeasurementKey
    StressAssessment --> PersonalBaseline : optional version reference
    StressAssessment --> HealthSample : optional source reference
    StressAssessment *-- StressInsight
    StressAssessment *-- AssessmentStatus
    StressAssessment --> AlgorithmSpec : version
    StressTrend --> StressAssessment : visible observations
```

| 模型 | 不變條件 |
|---|---|
| MeasurementKey | 型別、相容來源組、情境類組、量測協定／版本組、視窗類組與品質政策版本的組合；未知值依 BR-13。 |
| HealthSample、HeartbeatSeries | UUID 與型別可追蹤。同一來源時間與不同 UUID 不代表同筆；跨來源合併依核准政策。原始 beat offsets 只走記憶體。 |
| QualityReport | 結構有效與比較資格可各自判定。原因代碼有固定順序與明確 provenance。 |
| PersonalBaseline | 不可變版本，依 key 聚合已知在目標測量開始前結束的資料、使用者日曆政策、候選窗與資料涵蓋。缺門檻時回報未準備。 |
| StressAssessment | 具 ID、測量參考、基準參考、規格版本、狀態及非空理由；觀察與分數各自可空。快照與「最新視圖」分離。 |
| StressTrend | 邊界半開、值可空且附單位、kind、來源狀態與圖層。僅串接同系列同版本且符合核准缺口規則的點。 |

跨次同步可能重算同筆量測。新結果用新的輸入證據版本；保留可追溯紀錄及查詢有效性。以關聯 ID 維持分析來源；原樣本刪除時依 BR-17 撤下受影響的本機可見結果與重建。
