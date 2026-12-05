# 03 MVP 範圍與 MoSCoW

## Must

| ID | 功能 | 驗收 |
|---|---|---|
| RQ-001 | HealthKit 讀取授權 | AC-001 |
| RQ-002 | HRV SDNN 讀取 | AC-002 |
| RQ-003 | 心率 HR 讀取 | AC-003 |
| RQ-004 | 靜息心率 RHR 讀取 | AC-004 |
| RQ-005 | Heartbeat Series 可用性驗證 | AC-005 |
| RQ-006 | 健康資料品質驗證 | AC-006 |
| RQ-007 | 個人化歷史基準 | AC-007 |
| RQ-008 | 生理壓力評估與 HRV 個人比較 | AC-008 |
| RQ-009 | 初步驗證通過後才顯示 0–100 相對生理負荷 | AC-009 |
| RQ-010 | 理由、限制與非醫療文案 | AC-010 |
| RQ-011 | 測量時間與計算時間 | AC-011 |
| RQ-012 | Today 當日趨勢 | AC-012 |
| RQ-013 | 七天歷史與評估紀錄 | AC-013 |
| RQ-014 | 個人基準與 Settings | AC-014 |
| RQ-015 | 缺失、過期及異常處理 | AC-015 |
| RQ-016 | 本機版本化資料、可重試與清除 | AC-016 |
| RQ-017 | 自動測試與可重現行為 | AC-017 |
| RQ-018 | On-device、隱私與無執行時外部依賴 | AC-018 |
| RQ-019 | 三頁 UX、繁中與無障礙 | AC-019 |
| RQ-020 | 簡化架構、純 Swift 與可延伸性 | AC-020 |

## Should

| ID | 功能 | 驗收 |
|---|---|---|
| RQ-021 | 每日整體壓力評估 | AC-021 |
| RQ-022 | 30 天歷史趨勢 | AC-022 |
| RQ-023 | 背景資料更新 | AC-023 |
| RQ-024 | 本機壓力通知 | AC-024 |
| RQ-025 | 主觀壓力紀錄 | AC-025 |
| RQ-026 | Apple Watch App | AC-026 |

## Could

| ID | 功能 | 驗收 |
|---|---|---|
| RQ-027 | Widget | AC-027 |
| RQ-028 | Watch Complications | AC-028 |
| RQ-029 | 呼吸放鬆引導 | AC-029 |
| RQ-030 | 健康報告匯出 | AC-030 |
| RQ-031 | 生活習慣關聯分析 | AC-031 |
| RQ-032 | 多語系支援 | AC-032 |

## Won’t

| ID | 功能 | 驗收 |
|---|---|---|
| RQ-033 | Body Battery、Recovery Score、Sleep Score | AC-033 |
| RQ-034 | 登入、雲端 DB、後端、外部生成式 AI API | AC-034 |
| RQ-035 | 廣告、訂閱、內購與追蹤 SDK | AC-035 |

## 可交付邊界

Must 全數通過。RQ-009 的硬性要求是安全的條件閘門及 null 契約；0–100 顯示須另經核准。Should 依 Phase 1–2 可行性與時程逐項決策，預設從 Must 驗收起步。Could 供後續排序。Won’t 以發行範圍審查。

## 商業化

MVP 完全免費。未來候選為 Freemium、Lifetime 與 Subscription。預估免費涵蓋基礎監測、理由、個人基準及當日／7 天趨勢。候選付費為長期趨勢、進階報告、自訂通知、Watch 進階介面、Widget 及生活習慣關聯。Feature Entitlement 與 StoreKit 2 只記於 [ADR-004](adr/ADR-004-entitlements.md)。
