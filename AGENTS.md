# StressMonitor 專案規則

## 開始工作

1. 先讀 README、[產品範圍](docs/03-mvp-scope.md)、[Roadmap](docs/17-roadmap.md) 和有關 ADR。檢查 Git 狀態，保留既有工作。
2. 用 Requirement ID 定義變更範圍。若要求衝突，指出受影響的 ID、決策及可逆方案，請專案擁有人確認衝突；先完成無相依工作。
3. 依 Phase 門檻前進。Phase 0 完成後等待擁有人核准，才可開始 Phase 1。新增健康演算法參數、正式產品宣稱或 MVP 範圍變更需有決策紀錄及核准。
4. 採 Spec-Driven Development。先同步 SNA、IFD、業務規則、契約、AC 和追溯，再用 TDD 為核心規則寫失敗測試、最小實作及重構。所有改動都要可追溯。
5. 先跑能覆蓋受影響行為的測試與文件檢查。回報改動檔案、決策、已執行測試及結果、已知限制與下一步。待執行的測試明確標示。

## 架構與資料

- Domain 採 Pure Swift。Infrastructure 實作 HealthKit 與本機儲存介面。ViewModel 經 Application use case 取資料；時間、日曆與規格版本由邊界注入。優先 Apple 原生框架，採最小依賴。
- Read-only HealthKit、裝置端處理。健康資料與衍生資料禁止外傳、雲端備份與寫入遙測。Git、CI、fixtures、截圖、log、issues 和分享材料只用合成資料，禁止提交真實健康資料、憑證與 API key。
- 尊重缺失、過期、運動情境、權限不可觀測與來源差異。版本化規格與基準。以可驗證引用支持生理解讀，人工審核推論。競品僅使用公開資料；品牌、角色、視覺與原始碼維持原創。
- 未經同意不得 Git Push、發布 App 或購買付費服務。Repository 尚未設定遠端即可完成本機 Phase 0。

## Definition of Done

| 狀態 | 意義 |
|---|---|
| Implemented | 程式已接上正常入口，可執行指定工作流。 |
| Tested | 相關自動化案例已執行並保留結果。 |
| Verified | 對照規格、IFD、契約、規則、AC、裝置或隱私證據確認實作符合設計。文件可單獨標示一致性 Verified。 |
| Validated | 使用者代表或實際使用環境支持預期價值；健康指標需另具目標裝置與情境證據。 |
| Blocked | 缺權限、工具、資料或決策。記錄阻塞原因、受影響 ID 與解除條件。 |

每項功能完成需具備 SNA、IFD、業務規則、契約、AC、自動化測試、隱私驗收與追溯矩陣。真機、科學與使用者證據按各 Phase 取證。以獨立欄位或檢查點記錄狀態，避免用一項替代其他項。
