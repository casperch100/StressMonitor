# 17 Roadmap 與 Phase 門檻

以驗收門檻排序，不先承諾日期。Phase 0 完成後暫停並等待專案擁有人核准 Phase 1。

| Phase | Objective | Deliverables | Acceptance Criteria | Risks | Dependencies | Definition of Done |
|---|---|---|---|---|---|---|
| 0 Discovery & Modeling | 建立共用產品與領域設計。 | 需求、競品、SNA／IFD、契約、規則、研究、Spike 計畫、矩陣、ADR。 | 可追蹤 RQ 至 TC；模型及連結通過文件審查；研究證據與待決項列明。 | 競品與科學證據範圍、健康權利。 | 公開資料、既有工作區與產品目標。 | 文件實際在本機 Git Repo；Phase 1 核准待擁有人。 |
| 1 Technical Spike | 確認工具、簽署、HealthKit 及資料和本機儲存能力。 | 見 SPK-01–08，含真機證據、合成 fallback、可用性與風險決策。 | 四個類型均有觀測結果或可重現阻塞；SDNN 路線與 Beat Series 啟用範圍明確。 | Team、裝置、樣本、metadata 與同步。 | Phase 0 核准、Xcode、可用裝置或 synthetic。 | 所有必測項有狀態、證據或阻塞及解除條件；記錄進 Phase 2 準則。 |
| 2 Algorithm POC | 比較 M01–M04，先驗 M01/M02。 | Python reference、Swift、synthetic vectors、模型驗證報告、核准的設定或有理由的降級。 | 跨語言等價、驗證門檻預註冊、照顧缺值與活動。分數有 release gate 報告。 | 可比性、稀疏資料、授權與外推。 | Spike、配對參考證據、fixture 與研究政策核准。 | 報告區分已測、已驗證及尚無證據功能；產品分數能關閉。 |
| 3 MVP Development | 交付 iPhone 的 Must tie-in。 | 三頁 App、HealthKit／mock、版本基準、評估、chart、資料保護及自動化。 | Required IDs 對應 code 與 tests；開啟條件以 ADR-002。 | Store migration、UI 誤解、Watch 資料間隔。 | 部署下限、資料介面、POC 與測試矩陣。 | Must 標示 Implemented／Tested，記錄備援及剩餘風險。 |
| 4 Verification & Validation | 確認工程、裝置、隱私、用戶與方法。 | Unit／integration／UI、演算法比對、品質測試、隱私審查、真機矩陣及 UAT。 | RQ-001–020 按相應層級驗收；分數僅依 gate。 | 真機覆蓋不足、使用者誤讀。 | Phase 3 build、裝置、批准的 UAT 計畫。 | 各項分別標註 Tested／Verified／Validated／Blocked；重大問題已處理。 |
| 5 Release | 取得發布審查並釋出免費 MVP。 | TestFlight build、回饋紀錄、Store 宣告、隱私政策、support、送審與發行。 | 擁有人批准送審；符合適用 Apple Review、健康宣稱與裝置條件；清楚列資料能力。 | App Review、準備與相容性。 | Phase 4 結果、ADP／App Store Connect、品牌、已核准發布。 | 授權後有 TestFlight／Review 證據，正式發行可查並保留版本與回饋入口。 |

Should、Could 由各階段在 Must 風險已可控制後逐項確認，更新 SNA、IFD、契約及驗收。
