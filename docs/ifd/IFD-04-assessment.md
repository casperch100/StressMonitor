# IFD-04 生理壓力評估 · v0.1

| 項目 | 定義 |
|---|---|
| Trigger | 擷取有更新，或 Today 需要重建以量測時間為準的最新狀態。 |
| Actor | AP01 代表 BA01。 |
| Participants | AS05 評估、AS03 品質、AS04 基準、AS09 本機資料、DO07–DO12。 |
| Preconditions | 能取得輸入狀態；固定 asOf、快照與 specVersion。 |
| Input | target、品質、基準、可選 HR／RHR、故障及版本。 |
| Output | 快照含時間、狀態、原因、證據與可選比較及分數；最新視圖依 asOf 重算。 |
| Alternative Flow | 分數閘門關閉時依合格政策呈現比較；其他狀態依 IFD-07。M02、M03、M04 保留研究。 |
| Exception Flow | 交易失敗或規格不相容，回 unavailable 或 policyUnavailable，原歷史不被覆蓋。 |
| Postconditions | 只有成功提交的評估版本進入歷史；無效 score 一律 null。 |
| Acceptance Criteria | Must AC-008、AC-009、AC-010、AC-011、AC-016、AC-017、AC-020；納入後執行 AC-021、AC-025、AC-031；範圍排除驗收 AC-033。 |
| 追溯 | DC-03–DC-05、DC-09／BR-06–BR-11、BR-13、BR-17。 |

## Interaction Sequence

```mermaid
sequenceDiagram
    participant E as AS05 評估
    participant Q as AS03 品質
    participant B as AS04 基準
    participant R as AS09 本機資料
    E->>Q: 取得最新候選品質和情境
    Q-->>E: 品質與可比性
    opt 需要基準且允許讀取
        E->>B: 取得目標量測基準
        B-->>E: baseline 或原因
    end
    alt 符合比較條件
        E->>E: 產生量值、比較、理由及時間
        opt 分數閘門已核准
            E->>E: 計算版本化分數
        end
        E->>R: 寫入評估快照
        R-->>E: 成功或失敗
    else 缺失、過期或不合格
        E->>E: 依 IFD-07 回傳狀態與 null
    end
```
