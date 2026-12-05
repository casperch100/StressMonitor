# 04 System Context Diagram

```mermaid
flowchart LR
    U["User／BA01"]
    subgraph WATCH["Apple Watch／DEV02 · Apple 裝置邊界"]
        S["系統感測與資料記錄"]
    end
    subgraph PHONE["iPhone／DEV01 · Apple 裝置邊界"]
        HK["Apple HealthKit／TS01 · Apple 權限邊界"]
        subgraph SYSTEM["StressMonitor · 系統與 App 沙盒邊界"]
            APP["StressMonitor App／AP01"]
            DB["Local Storage／TS02"]
        end
        HK -->|"授權 UI、可讀樣本或不可判定空集合"| APP
        APP -->|"請求最小讀取範圍、前景查詢"| HK
        APP -->|"寫入本機版本化紀錄"| DB
        DB -->|"讀取觀察、基準、設定"| APP
    end
    U -->|"查看、手動更新與設定"| APP
    U -->|"配戴及量測"| S
    U -->|"操作系統授權選項"| HK
    APP -->|"量測時間、觀察解釋、趨勢"| U
    S -->|"Apple 管理的健康資料同步；可能延遲"| HK
```

| 流向 | 傳遞內容 | 邊界與限制 |
|---|---|---|
| Watch → iPhone | 由 Apple 管理的量測同步。 | 外部於 App。MVP 對同步排程、延遲與可用性無控制權。 |
| User ↔ HealthKit | 系統授權、變更與撤回。 | 每種類型獨立授權。App 無法從空結果證實使用者拒絕。 |
| HealthKit ↔ App | SDNN、HR、RHR、Heartbeat Series；型別最小化。 | 僅讀入本機。用途說明與查詢分離，依 SNA TS01、DC-01 至 DC-03。 |
| App ↔ Local Storage | 正規化量值、版本化基準／結果、必要追溯、非敏感設定。 | App 沙盒、資料保護、健康資料目錄排除備份。鎖定或儲存失敗有明確狀態。 |
| User ↔ App | 操作、理由、限制、測量時間及缺口。 | 裝置本機。避免敏感資料流入日誌、通知預覽或分享路徑。 |

iPhone 與 Watch 是 Technology Device。圖中 Device 或沙盒的容器是邊界標示。MVP 禁止 App 網路健康資料流、伺服器與雲端備份。使用者在 Apple Health 中選擇的系統級同步，由 Apple 與使用者控制。App 自己的本機資料清除不修改 Apple Health 原始樣本。
