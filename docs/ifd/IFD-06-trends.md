# IFD-06 歷史趨勢查詢 · v0.1

| 項目 | 定義 |
|---|---|
| Trigger | 選 Trends，查看近七日圖。 |
| Actor | BA01 User。 |
| Participants | AS06 趨勢、AS09 本機資料、DO09、DO13。 |
| Preconditions | 有可讀本機快照，或可回傳空集合；時區與 asOf 有效。 |
| Input | today／last7Days、zoneID、selectedAt、visibleSnapshotID。 |
| Output | 排序後的點、日曆缺口、圖層鍵與個人參考範圍帶。評估紀錄保存在本機，不在趨勢頁列出（2026-12-13 擁有人決定）。 |
| Alternative Flow | 整日無資料、今日仍未結束、部分點不可用或混版本。顯示有意義的缺口與圖層。 |
| Exception Flow | 儲存鎖定或查詢錯誤時顯示 unavailable，避免用空圖掩蓋故障。 |
| Postconditions | 此為唯讀查詢；舊觀察維持原版本。時區改變只改查詢時的分日。 |
| Acceptance Criteria | Must AC-012、AC-013、AC-019；納入後執行 AC-021、AC-022、AC-030。 |
| 追溯 | DC-06、DC-09／BR-10、BR-12、BR-17、BR-19。 |

## Interaction Sequence

```mermaid
sequenceDiagram
    actor U as BA01 User
    participant G as AS06 趨勢
    participant R as AS09 本機資料
    U->>G: 選擇今日或近七天
    G->>G: 依時區建立半開日曆區間
    G->>R: 查詢同一快照下的歷史
    R-->>G: 量測紀錄或錯誤
    alt 快照可讀
        G->>G: 依事件時間排序、分層與標記缺值
        G-->>U: 顯示近七日圖與感受時間軸（BR-25）
    else 快照不可讀
        G-->>U: 顯示暫時無法取得紀錄
    end
```
