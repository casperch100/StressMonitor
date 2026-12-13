# IFD-05 Today 儀表板及 Settings 入口 · v0.1

| 項目 | 定義 |
|---|---|
| Trigger | 開啟 Today、回到前景、更新或從分頁選 Settings。 |
| Actor | BA01 User。 |
| Participants | AS07 Today、AS02 擷取、AS05 評估、AS06 趨勢、AS08 Settings、DO03、DO04、DO08–DO18。 |
| Preconditions | App 可讀本機偏好與時區；沒有 HealthKit 資料也能開啟三分頁。 |
| Input | asOf、refreshRequested、zoneID、可見快照與 Settings action。 |
| Output | 最新觀察、狀態、範圍儀表（DC-10）、HRV、選用 HR／RHR、呼吸率與血氧飽和度（BR-21，只顯示數值與時間）、今日步數（DC-11）、量測時間、當日趨勢；Settings 取得基準、可用性、原理及版本。 |
| Alternative Flow | 分數關閉，展示合格 HRV 量值、時間與可用比較。選 Settings 時依 DC-08 檢查授權及本機控制。 |
| Exception Flow | 更新錯誤採 IFD-07，已提交歷史可帶時間與舊資料標記呈現。 |
| Postconditions | 顯示狀態有文字／VoiceOver，支援深色與 Dynamic Type。 |
| Acceptance Criteria | Must AC-003、AC-004、AC-009、AC-010、AC-011、AC-012、AC-014、AC-019；納入後執行 AC-024、AC-025、AC-026、AC-027、AC-028、AC-029、AC-032；範圍排除驗收 AC-033、AC-035。 |
| 追溯 | DC-05–DC-08、DC-10、DC-11／BR-08、BR-09、BR-11、BR-12、BR-16、BR-18、BR-19、BR-20、BR-21。 |

## Interaction Sequence

```mermaid
sequenceDiagram
    actor U as BA01 User
    participant T as AS07 Today
    participant I as AS02 擷取
    participant E as AS05 評估
    participant G as AS06 趨勢
    participant S as AS08 Settings
    U->>T: 查看 Today 或更新
    opt 需要前景查詢
        T->>I: 擷取並提交當前資料
        I-->>T: 快照及可用性
    end
    T->>E: 組合最新測量與時效
    E-->>T: 觀察、狀態、原因
    T->>T: 組合範圍儀表（DC-10，純函式）
    T->>G: 取得當日點與缺口
    G-->>T: 依測量時間的資料
    T-->>U: 顯示狀態、儀表、測量時間及趨勢
    opt 第一次開啟或沒有資料（BR-23）
        T-->>U: 暫無資料與「允許讀取 Apple 健康」
        U->>T: 允許讀取
        T->>I: 請求唯讀權限並讀取
    end
    T->>I: 讀取昨晚睡眠（BR-26，不寫入快照）
    T->>I: 讀取今天的心率樣本（BR-27，不寫入快照）
    T-->>U: 兩個大數字、狀態與今天 0–24 時圖；前景每 5 分鐘更新
    opt 使用者記錄現在的感受（RQ-025）
        U->>T: 點「記錄現在的感受」展開
        U->>T: 點 1–5
        T->>T: 立即存到本機並顯示「已記下」（BR-25）
        U->>T: 可選標籤，按完成
        T-->>U: 收成一行確認；3 分鐘內只能修改同一筆
    end
    opt 使用者點數據旁的說明（RQ-040）
        U->>T: 開啟說明卡片
        T-->>U: 這是什麼、怎麼看、可能影響它的事、來源與提醒（BR-22）
    end
    opt 使用者選擇 Settings
        U->>S: 閱讀基準及資料可用性
        S-->>U: 設定摘要與可行動入口
    end
```
