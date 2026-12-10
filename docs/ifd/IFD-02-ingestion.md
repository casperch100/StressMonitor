# IFD-02 健康資料讀取與驗證 · v0.1

| 項目 | 定義 |
|---|---|
| Trigger | App 進前景、手動更新、授權流程後查詢。 |
| Actor | BA01 User；前景 lifecycle 由 AP01 發起。 |
| Participants | AS02 擷取、TS01 HealthKit、AS03 品質、AS09 本機資料、DO01–DO07、DO17、DO18。 |
| Preconditions | 未暫停；HealthKit 支援；已建立 bounded query；只保留已提交的 cursor。 |
| Input | 量測期間、每種類型 cursor、asOf、品質政策。 |
| Output | 每類型資料與品質／可用性；保存量值及一致快照，系列結果供本機可用性研究。 |
| Alternative Flow | 部分類型無可讀樣本；以可用類型繼續。Heartbeat Series 為空或無合格段時不阻礙 SDNN。 |
| Exception Flow | 查詢終止錯誤或 DB 提交失敗時保持該類型前次快照及游標；必要類型失敗交 IFD-07。 |
| Postconditions | 原始 offsets 留記憶體；成功類型依交易提交；顯式刪除時撤下受影響資料與版本。 |
| Acceptance Criteria | Must AC-002、AC-003、AC-004、AC-005、AC-006、AC-016、AC-018；納入後執行 AC-023、AC-026；範圍排除驗收 AC-034。 |
| 追溯 | DC-02、DC-03、DC-09／BR-02、BR-03、BR-04、BR-14、BR-17、BR-21。 |

## Interaction Sequence

```mermaid
sequenceDiagram
    participant I as AS02 擷取
    participant H as TS01 HealthKit
    participant Q as AS03 品質
    participant R as AS09 本機資料
    I->>R: 讀取已提交 cursor
    R-->>I: 第一頁或增量位置
    loop 各資料型別
        I->>H: 查詢樣本與刪除
        H-->>I: 樣本摘要、空集合或錯誤
        opt 找到 Heartbeat Series
            I->>H: 執行 Series Query
            H-->>I: offsets、gap、完成或錯誤
        end
        alt 完整查詢結果
            I->>Q: 正規化樣本與品質判定
            Q-->>I: 量值、證據與理由
            I->>R: 原子提交本類型及 cursor
            R-->>I: 成功 revision 或保留舊 revision
        else 查詢失敗
            I->>I: 留下類型錯誤與前次 cursor
        end
    end
```
