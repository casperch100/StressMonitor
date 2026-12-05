# IFD-01 首次啟動與 HealthKit 授權 · v0.1

| 項目 | 定義 |
|---|---|
| Trigger | 首次啟動後選取連結 Apple Health，或 Settings 中主動重試。 |
| Actor | User（BA01，扮演 BRL01） |
| Participants | AS08 Settings、AS01 授權、TS01 HealthKit、AS02 擷取、DO14。 |
| Preconditions | iPhone App 啟動；已提供清楚用途、讀取型別及本機處理說明。 |
| Input | requestedAt、四種 readTypes、平台可用性（DC-01）。 |
| Output | 請求結果及可見性摘要，各自有時間；UI 維持可操作。 |
| Alternative Flow | 稍後連結、只給部分權限、授權流程完成後查到空資料。呈現目前無可讀資料與查看設定入口。 |
| Exception Flow | 平台不可用或請求失敗，呈現平台／請求狀態。已暫停的本機匯入暫停查詢。 |
| Postconditions | 無健康資料寫入系統；授權完成不成為 granted 狀態；初次可見性經實際查詢取得。 |
| Acceptance Criteria | Must AC-001、AC-018；範圍排除驗收 AC-034。 |
| 追溯 | DC-01、DC-02、DC-08／BR-01、BR-14、BR-15。 |

## Interaction Sequence

```mermaid
sequenceDiagram
    actor U as BA01 User
    participant S as AS08 Settings
    participant A as AS01 授權
    participant H as TS01 HealthKit
    participant I as AS02 擷取
    U->>S: 連結 Apple Health
    S->>A: 送出 readTypes 與 requestedAt
    A->>H: 檢查平台；只讀授權
    alt 平台可用且流程結束
        H-->>A: 請求結果
        A-->>S: 傳回 requestOutcome
        opt 使用者完成且仍可查詢
            S->>I: 取得可見性
            I-->>S: 按類型回傳結果
        end
    else 平台不可用或請求失敗
        A-->>S: 傳回可辨識狀態
    end
    S-->>U: 顯示摘要與可行動選項
```
