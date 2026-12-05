# 12 技術架構

採簡化 Clean Architecture，單一 iPhone App，可依需要將 Domain 拆成可獨立測試的 Swift target。Phase 0 僅定義責任及依賴。實際最低 iOS、Xcode、SDK 和儲存引擎由 Phase 1 取證。

```mermaid
flowchart LR
    UI["Presentation · SwiftUI / Charts"] --> UC["Application · Use Cases"]
    UC --> D["Domain · Pure Swift"]
    UC --> PORTS["Application · Ports"]
    AD["Infrastructure · HealthKit / Local Store"] -. "實作 Ports" .-> PORTS
    AD --> D
    ROOT["App Composition Root"] --> UI
    ROOT --> AD
```

| Layer | 職責 |
|---|---|
| Presentation | SwiftUI、Swift Charts、Today／Trends／Settings ViewModel。ViewModel 負責顯示狀態及取消任務，藉 use cases 更新。繁中 String Catalog、Typography 支援 Dynamic Type、文字／圖示與 VoiceOver 狀態、Light／Dark 語意色。圖表提供可讀的數值及日期摘要。 |
| Application | Authorization、Sync Health Data、Build Baseline、Assess Stress、Get Stress Trend；Today／Settings 組裝，時鐘、日曆、policy registry、repository ports 由此整合。 |
| Domain | HealthSample、PersonalBaseline、StressAssessment、StressInsight、AssessmentStatus；HRVCalculator、DataQualityRules、BaselineEngine、StressEngine、InsightEngine、TrendEngine 為角色名，實作從最小純函式與值物件開始。只依賴 Swift 標準能力及必要 Foundation 值型別。 |
| Infrastructure | HealthKit Adapter、Health Data Repository、Assessment Repository、Local Persistence、Mock Health Data Provider。使用實際 OS query、型別映射、資料保護、單次寫入與可重試錯誤翻譯。 |
| Composition Root | 注入 live／synthetic provider、clock、版本政策與儲存；合成資料只在測試或明確標示的開發 build。 |

## 同步、儲存與隱私

- 前景刷新是常態。初次 bounded backfill 與後續 anchor 策略由 Spike 驗證。逐種類型使用有生命週期的 cursor，安全處理游標失效、重抓、批次重送、較晚到達及 HealthKit 顯式刪除。使用 App 級序列化寫入及 snapshot revision 避免並行結果覆蓋。
- 資料最小化。保存正規化量值、必要 source group、版本證據及明確時間。原始 beat offsets 只暫留記憶體。沙盒儲存包含主檔及 sidecar，設定 Data Protection、在健康資料目錄排除備份並在真機驗證。鎖定時以適用的不可用狀態延後。
- SwiftData 為候選，需證實 schema migration、唯一鍵／重試、交易與原子 cursor、備份排除、保護及清除。若不滿足，評估 Core Data 或小型 SQLite store。裝置內的 health store 與快照保留以 DC-09、DEC-05 及 ADR-003 為準。禁止內建網路分析 pipeline。
- MVP 以薄介面與版本化型別支持後續新增資料來源與領域，付費擴充只記錄 ADR-004。

## 原則落實

| 原則 | 實作責任與證據 |
|---|---|
| P01、P02、P06 | 本機存取、沙盒取證、斷網流程、無健康資料網路流與備份；BR-14、TC-018。 |
| P03、P04、P08 | 額外分數閘門、引用可追溯、原因碼與發布文案；BR-08、09、13、TC-008–010。 |
| P05、P09 | 固定快照／時鐘／版本、品質分類與安全缺值；BR-03–08、TC-006–009、015、017。 |
| P07、P10 | Pure Swift Domain、可替換 ports、版本化規則；TC-020、ADR-002–004。 |

只在 Phase 3 後確認 UI 實作及 CI。GitHub Actions 為 CI 候選，CI 使用 Synthetic Fixtures。iOS 編譯及 Simulator job 必須固定支援的 Xcode runner；Release 前在指定裝置驗證。
