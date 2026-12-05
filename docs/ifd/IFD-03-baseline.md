# IFD-03 個人化基準建立 · v0.1

| 項目 | 定義 |
|---|---|
| Trigger | 評估需要指定量測與相容的歷史基準，或資料更正後依目標重建。 |
| Actor | AP01 App，代表 BA01 使用者。 |
| Participants | AS04 基準、AS09 本機資料、AS03 品質、DO02、DO06–DO08。 |
| Preconditions | 有效的候選量測、有版本的規則與已提交的 snapshot 可供查詢。 |
| Input | 目標量測、MeasurementKey、當時的量測窗起點、歷史候選窗與政策。 |
| Output | ready 與不可變基準版本，或 insufficient／policyUnavailable 與計數。 |
| Alternative Flow | 僅有其他 metric、來源或情境時，排除後依合格樣本與日數回報不足。 |
| Exception Flow | 版本缺失回 policyUnavailable；讀寫失敗回 unavailable，由呼叫者處理。 |
| Postconditions | 所有候選早於目標 startAt；基準可追蹤輸入與版本；更新不回寫既存快照。 |
| Acceptance Criteria | Must AC-007、AC-016、AC-017。 |
| 追溯 | DC-03、DC-04、DC-09／BR-05、BR-06、BR-17。 |

## Interaction Sequence

```mermaid
sequenceDiagram
    participant B as AS04 基準
    participant R as AS09 本機資料
    participant Q as AS03 品質
    B->>R: 讀取早於目標的有界快照
    R-->>B: 候選與 revision，或錯誤
    alt 快照可用
        B->>Q: 讀取及驗證候選的品質證據
        Q-->>B: 相容性基礎與排除理由
        alt 規格核准且滿足門檻
            B->>B: 分組、穩定排序及建立版本
            B->>R: 依 revision 保存基準
            R-->>B: 成功或失敗
        else 資料或政策不足
            B->>B: 傳回 nullable baseline
        end
    else 本機讀取失敗
        B->>B: 回傳錯誤
    end
```
