# IFD-07 資料不足、過期與異常處理 · v0.1

| 項目 | 定義 |
|---|---|
| Trigger | 發現不可讀資料、過期、未核准政策、基準不足或其他異常；或使用者暫停／清除。 |
| Actor | BA01 User 及 AP01 前景流程。 |
| Participants | AS02 擷取、AS03 品質、AS05 評估、AS07 Today、AS08 Settings、AS09 本機資料、DO07、DO09、DO11、DO12。 |
| Preconditions | 已取得 asOf 與故障／品質證據，或使用者確認本機動作。 |
| Input | Policy、可見性、快照版本、候選樣本時間及 Settings action。 |
| Output | 依 BR-07 取主狀態及原因，score null；回傳明確時效、可行動選項及舊歷史。 |
| Alternative Flow | 可重試、查看 Apple Health、等待新資料、累積基準，或從 Settings 暫停、清除後再主動恢復。 |
| Exception Flow | 儲存出錯時清除不得假裝成功；系統無法判定讀權限時禁止宣稱已拒絕。 |
| Postconditions | 沒有有效新分數；成功清除時本機資料移除且保留暫停偏好；原 HealthKit 資料維持。 |
| Acceptance Criteria | Must AC-001、AC-005、AC-006、AC-008、AC-010、AC-011、AC-012、AC-014、AC-015、AC-016、AC-018；納入後執行 AC-023、AC-024。 |
| 追溯 | DC-01–DC-03、DC-05、DC-07–DC-09／BR-07、BR-08、BR-11、BR-13–BR-15、BR-17。 |

## Interaction Sequence

```mermaid
sequenceDiagram
    actor U as BA01 User
    participant T as AS07 Today
    participant E as AS05 評估
    participant S as AS08 Settings
    participant R as AS09 本機資料
    E-->>T: 主狀態、理由、nullable score
    T-->>U: 說明限制與可行動選項
    alt 使用者確認暫停或清除
        U->>S: 本機控制
        S->>R: 依 revision 提交偏好或清除
        R-->>S: 成功或明確錯誤
        S-->>U: 顯示結果
    else 使用者選取重試
        U->>T: 發起前景更新
        T->>T: 依 IFD-02 重新擷取
    end
```
