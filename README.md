# StressMonitor

StressMonitor 是以 Apple Watch 與 Apple Health 資料為基礎的 iPhone 健康管理專案。第一版回答三個問題：最近一次可用的生理觀察是什麼、為何得到這項解讀，以及今天和最近七個日曆日出現了哪些變化。專案名稱暫定；介面預設繁體中文。產品提供一般健康資訊，禁止疾病診斷、醫療決策與心理壓力測量宣稱。

## 開發環境

需要完整 Xcode，以及 iOS 與 watchOS 平台。iPhone 的 `StressMonitor` scheme 會一併建置並內嵌 Apple Watch companion，缺少 watchOS 平台時 iPhone 也無法建置或 Archive。首次建置前執行 `mvp/verification/check_toolchain.sh`；缺少平台時依提示執行 `xcodebuild -downloadPlatform watchOS`。

## Apple Watch Demo

Apple Watch 合成資料版使用 Xcode 的 `StressMonitorWatch` scheme，選擇 Apple Watch 模擬器後按 Run。可查看今日 HRV、量測時間與比較依據。配對 iPhone 的 `StressMonitor` 可提供合成摘要，手錶也能產生本機示範。見 [Watch Demo 驗收範圍](docs/26-watch-companion-demo.md)。

## 介面方向

Today、Trends 與 Watch 以範圍儀表呈現「今天落在你平常範圍的哪裡」，不顯示 0–100 分數。見 [UI 範圍儀表與趨勢](docs/27-ui-range-gauge.md) 與 [ADR-006](docs/adr/ADR-006-range-gauge.md)。

今日步數作為背景資訊顯示在 Today 與 Watch 示範，不進入評估。見 [今日步數](docs/28-daily-steps.md) 與 [ADR-007](docs/adr/ADR-007-daily-steps.md)。

心率、呼吸率與血氧飽和度只顯示數值與量測時間，不做任何判斷。見 [心率、呼吸率與血氧](docs/29-vitals-display.md) 與 [ADR-008](docs/adr/ADR-008-vitals-display-only.md)。

## Phase 0 審查入口

1. [產品定位與待決事項](docs/01-product-vision.md)、[Welldo 競品分析](docs/02-competitor-analysis.md)、[MoSCoW](docs/03-mvp-scope.md)
2. [系統邊界](docs/04-system-context.md)、[SNA](docs/05-sna-architecture.md)、[IFD](docs/ifd/README.md)、[語意字典](docs/06-semantic-dictionary.md)、[領域模型](docs/07-domain-model.md)
3. [資料契約](docs/08-data-contracts.md)、[業務規則](docs/09-business-rules.md)、[演算法研究](docs/10-stress-algorithm-research.md)、[評估規格](docs/11-stress-algorithm-specification.md)
4. [技術架構](docs/12-technical-architecture.md)、[Technical Spike 計畫](docs/13-technical-spike.md)、[追溯矩陣](docs/14-traceability-matrix.md)、[驗收條件](docs/15-acceptance-criteria.md)、[測試計畫](docs/16-test-plan.md)
5. [Roadmap](docs/17-roadmap.md)、[風險登錄](docs/18-risk-register.md)、[來源](docs/19-references.md)、[ADR](docs/adr/README.md)

## 本機狀態

2026-12-05（Asia/Taipei）檢查。原工作目錄只有空的交付與工作子目錄。已在交付目錄建立本機 Git main Repository，並將 [casperch100/StressMonitor](https://github.com/casperch100/StressMonitor) 設為 origin。設定時遠端尚無提交。macOS 26.6.2（25G83，arm64）、Apple Swift 6.3.3、Apple Git 2.50.1、Python 3.9.6。選用 Apple Command Line Tools，標準安裝位置未找到 Xcode；iOS SDK、Simulator 與真機簽署均待 Phase 1。詳見 [環境檢查及證據範圍](docs/13-technical-spike.md#環境實查)。

## 完成狀態

Phase 0–4 已通過審查。Phase 5 已備妥本機 TestFlight、App Store Connect、隱私政策與送審資料。iOS Archive、真機簽署與 HealthKit 實測維持 Blocked，UAT 待執行，0–100 分數維持關閉。現停在 Phase 5 審查點，上傳、送審與發布均待擁有人核准。見 [Phase 5 發布準備與阻塞](docs/25-phase5-release-readiness.md)、[Phase 4 驗證](docs/23-phase4-verification.md) 與 [UAT 計畫](docs/24-uat-plan.md)。工程規則見 [AGENTS.md](AGENTS.md)。

## Phase 0 文件一致性審查

| 檢查 | 結果 |
|---|---|
| Repository 交付 | 36 個新增檔案。README 與 AGENTS、19 份主文件、7 個 IFD 與索引、5 份 ADR 與索引、1 個 ArchiMate Exchange 模型。 |
| 文件追溯 | 35 條 RQ → SNA → IFD → BR → DC → AC → TC 鏈均可回查。7 個 IFD 的 AC 回鏈與矩陣一致。檢查涵蓋 17 條規則、9 份契約、66 個本機 Markdown 連結。 |
| 圖與模型 | 11 個 Mermaid 圖通過 11.12.0 語法解析。64 個 SNA 元素與 125 條關聯在 Markdown 和 XML 一致；通過 Archi 3.2 關聯矩陣及 Open Exchange 3.1 XSD。桌面建模工具實際匯入待驗。 |
| 工程與科學取證 | 文件層級 Verified。App 實作、產品自動化、真機簽署、HealthKit 讀取與科學效力驗證留待指定 Phase。 |

一致性審查釐清了增量零筆與不可判定空結果的差異，以及即時重播和歷史補算的資料邊界。
