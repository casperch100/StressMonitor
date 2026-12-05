# StressMonitor

StressMonitor 是以 Apple Watch 與 Apple Health 資料為基礎的 iPhone 健康管理專案。第一版回答三個問題：最近一次可用的生理觀察是什麼、為何得到這項解讀，以及今天和最近七個日曆日出現了哪些變化。專案名稱暫定；介面預設繁體中文。產品提供一般健康資訊，禁止疾病診斷、醫療決策與心理壓力測量宣稱。

## Phase 0 審查入口

1. [產品定位與待決事項](docs/01-product-vision.md)、[Welldo 競品分析](docs/02-competitor-analysis.md)、[MoSCoW](docs/03-mvp-scope.md)
2. [系統邊界](docs/04-system-context.md)、[SNA](docs/05-sna-architecture.md)、[IFD](docs/ifd/README.md)、[語意字典](docs/06-semantic-dictionary.md)、[領域模型](docs/07-domain-model.md)
3. [資料契約](docs/08-data-contracts.md)、[業務規則](docs/09-business-rules.md)、[演算法研究](docs/10-stress-algorithm-research.md)、[評估規格](docs/11-stress-algorithm-specification.md)
4. [技術架構](docs/12-technical-architecture.md)、[Technical Spike 計畫](docs/13-technical-spike.md)、[追溯矩陣](docs/14-traceability-matrix.md)、[驗收條件](docs/15-acceptance-criteria.md)、[測試計畫](docs/16-test-plan.md)
5. [Roadmap](docs/17-roadmap.md)、[風險登錄](docs/18-risk-register.md)、[來源](docs/19-references.md)、[ADR](docs/adr/README.md)

## 本機狀態

2026-12-05（Asia/Taipei）檢查。原工作目錄只有空的交付與工作子目錄。已在交付目錄建立本機 Git main Repository，並將 [casperch100/StressMonitor](https://github.com/casperch100/StressMonitor) 設為 origin。設定時遠端尚無提交。macOS 26.6.2（25G83，arm64）、Apple Swift 6.3.3、Apple Git 2.50.1、Python 3.9.6。選用 Apple Command Line Tools，標準安裝位置未找到 Xcode；iOS SDK、Simulator 與真機簽署均待 Phase 1。詳見 [環境檢查及證據範圍](docs/13-technical-spike.md#環境實查)。

## 完成狀態

Phase 0–2 已通過審查。Phase 3 已建立 iPhone MVP、合成資料流程與唯讀 HealthKit adapter。iOS 建置、真機簽署與實際健康資料讀取維持 Blocked，0–100 分數維持關閉。目前停在 Phase 3 審查點。見 [Phase 1 HealthKit 結果](docs/20-phase1-healthkit-results.md)、[Phase 2 POC 結果](docs/21-phase2-algorithm-poc.md) 與 [Phase 3 MVP 啟動方式及測試](docs/22-phase3-mvp.md)。工程規則見 [AGENTS.md](AGENTS.md)。

## Phase 0 文件一致性審查

| 檢查 | 結果 |
|---|---|
| Repository 交付 | 36 個新增檔案。README 與 AGENTS、19 份主文件、7 個 IFD 與索引、5 份 ADR 與索引、1 個 ArchiMate Exchange 模型。 |
| 文件追溯 | 35 條 RQ → SNA → IFD → BR → DC → AC → TC 鏈均可回查。7 個 IFD 的 AC 回鏈與矩陣一致。檢查涵蓋 17 條規則、9 份契約、66 個本機 Markdown 連結。 |
| 圖與模型 | 11 個 Mermaid 圖通過 11.12.0 語法解析。64 個 SNA 元素與 125 條關聯在 Markdown 和 XML 一致；通過 Archi 3.2 關聯矩陣及 Open Exchange 3.1 XSD。桌面建模工具實際匯入待驗。 |
| 工程與科學取證 | 文件層級 Verified。App 實作、產品自動化、真機簽署、HealthKit 讀取與科學效力驗證留待指定 Phase。 |

一致性審查釐清了增量零筆與不可判定空結果的差異，以及即時重播和歷史補算的資料邊界。
