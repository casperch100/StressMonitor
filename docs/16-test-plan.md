# 16 測試計畫

本頁保留 Phase 0 定義的案例。Phase 4 以 SwiftPM 合成檢查執行可在 macOS 驗證的 Domain 與整合案例，使用注入時鐘、時區及隔離本機目錄。HealthKit 用原生介面與合成資料取證，iPhone XCUI、簽署、同步及資料保護仍待裝置驗證。結果見 [Phase 4 驗證報告](23-phase4-verification.md) 與 [UAT 驗收計畫](24-uat-plan.md)。

| Test Case | AC | 層級 | 方法與證據 |
|---|---|---|---|
| TC-001 | AC-001 | Integration／真機 | Mock 授權完成、取消、空集合、部分資料；真機確認用途說明與各類型控制。 |
| TC-002 | AC-002 | Adapter | 以合成 HealthKit 回應驗證 ms 正規化、來源、空批次及 payload 拒絕。 |
| TC-003 | AC-003 | Integration | 以同時、較舊、缺失三組 HR 驗證顯示、獨立時間與零權重。 |
| TC-004 | AC-004 | Integration | 以獨立 RHR 與 HR、空 RHR 樣本驗證資料型別與分數未受影響。 |
| TC-005 | AC-005 | Unit／真機 | 合成系列驗證 gap 與錯誤；真機逐場景記錄有樣本、無樣本或阻塞。 |
| TC-006 | AC-006 | Unit | 注入非有限值、重複、未來、次序錯、缺口、活動及來源未知案例。 |
| TC-007 | AC-007 | Unit | 放入目前／未來、混來源、混量測情境和不足天數；重跑比較版本與候選。 |
| TC-008 | AC-008 | Unit | 組合有效、基準不足、過期與運動；觀察與分數依契約各自可空。 |
| TC-009 | AC-009 | Unit／研究 | 先以合成輸入驗證拒絕開啟。僅在 Phase 2 核准後驗證邊界、同值與 Py／Swift 一致。 |
| TC-010 | AC-010 | UI／UAT | 斷言 reason code 到 zh-Hant 字串；UAT 要求正確複述原因及限制。 |
| TC-010-G | AC-010 | Unit／UI | MVPChecks 驗證 DC-10：位置與刻度範圍、各狀態（within／above／below／noBaseline／stale／hidden）、量值等於 lower／upper 的邊界、無範圍、被夾住的位置；UI 檢查主畫面同時有狀態文字、儀表與毫秒值，且無分數字樣。 |
| TC-010-V | AC-010 | UI | 合成「活動中」情境（不能比較但有數值）：大字為 HRV 數值與「毫秒」，有「還不跟你的平常比較」，沒有「這筆先不拿來比較」大標題；MVPChecks 檢查哪些狀態以數值為主。 |
| TC-011 | AC-011 | Integration | 用不同測量、匯入、計算時刻與跨時區輸入驗證 Today 和紀錄。 |
| TC-011-R | AC-011 | Unit／UI | MVPChecks 驗證狀態標題不含「這次」、`SourceText` 的上次成功讀取與尚未讀取文字；iPhone UI 測試以 `-uiTestAppleHealthMode` 確認進入 Apple 健康模式即讀取並顯示上次成功讀取，Today 與 Trends 不出現「這次」。 |
| TC-012 | AC-012 | Unit／UI | 注入不連續今日點、全天無資料及 DST，檢查缺口與不跨日。 |
| TC-012-T | AC-012 | UI | 趨勢圖以點呈現且不連線、範圍帶存在、無資料日標示「無資料」、今天的點為空心；含缺日的七日範例。；趨勢頁不出現「量測紀錄」清單（2026-12-13）。 |
| TC-013 | AC-013 | Integration | 跨月和時區查詢，混基準版本、空日、同測量時間及晚到資料。 |
| TC-014 | AC-014 | UI／UAT | 檢查設定頁欄位；以成人目標使用者完成 What、Why、Trend 三個複述任務。 |
| TC-015 | AC-015 | Unit／UI | 覆蓋空資料、過期、未核准 freshness、異常與服務出錯，檢查結果和文案。 |
| TC-016 | AC-016 | Integration／真機 | 模擬交易失敗、重送、刪除、暫停、重啟、清除及鎖定。 |
| TC-017 | AC-017 | Unit／CI | 固定 clock 比對排序、重試、版本、各狀態與同一輸出。 |
| TC-018 | AC-018 | Privacy／真機 | 檢查 entitlements、依賴、備份排除、離線、記錄與清除；用合成資料做網路測試。 |
| TC-019 | AC-019 | UI／UAT | UI 測最大字級、VoiceOver、Dark Mode、zh-Hant 與字串外部化。 |
| TC-019-G | AC-019 | UI／UAT（iPhone UI 測試：`mvp/iPhoneUITests`） | 最大字級、VoiceOver 讀出儀表與趨勢的文字等價、深色模式；灰階截圖仍可辨識狀態；檢查沒有紅綠式好壞色彩。 |
| TC-019-D | AC-019 | 單元／UI／建置 | BR-23：空欄位文字為「暫無資料」；Apple 健康模式的設定頁沒有示範切換；今日頁在沒有資料時提供「允許讀取 Apple 健康」；Release 二進位不含示範切換文字與測試啟動參數。 |
| TC-020 | AC-020 | Architecture | 編譯 Pure Swift Domain；查依賴、版本政策與用 mock 驗證 use case。 |
| TC-021 | AC-021 | 研究／UI | 啟用才驗證完整日、局部日、空日和單次圖層隔離。 |
| TC-022 | AC-022 | Unit | 啟用才驗證跨月 DST 與空日。 |
| TC-023 | AC-023 | 真機 | 啟用才在真機檢查喚醒、延遲、鎖定及重送。 |
| TC-024 | AC-024 | UI／真機 | 啟用才測取消、拒絕、過期及隱私預覽。 |
| TC-025 | AC-025 | 單元／UI／稽核 | MVPChecks：DC-12 驗證（1–5、標籤清單）、儲存與重開、修改同一筆的數字、刪除、清除、3 分鐘冷卻邊界（179 秒仍冷卻、180 秒結束）；iPhone UI：點數字儲存、加標籤、完成後收起且 1–5 隱藏、修改改同一筆、趨勢頁出現感受標記；privacy_audit：感受紀錄不寫入 HealthKit、不進 WatchConnectivity。 |
| TC-026 | AC-026 | 真機 | 啟用才測斷線、同步延遲與顯示狀態。 |
| TC-026-R | AC-026 | 單元／稽核 | MVPChecks：真實摘要標示 Apple 健康、不重算過期；暫停與沒有資料時不產生摘要；payload 欄位白名單；schema 2 使用新的 context key。privacy_audit 第 7 項：白名單不含呼吸率、血氧、感受、心跳序列，暫停必有撤回路徑。 |
| TC-027 | AC-027 | UI／真機 | 啟用才檢查鎖定狀態、過期與預覽。 |
| TC-028 | AC-028 | 真機 | 啟用才驗證 timeline 與更新延遲。 |
| TC-029 | AC-029 | UI | 啟用才驗證文案與資料上下文隔離。 |
| TC-030 | AC-030 | Privacy | 檢查 MVP 無匯出路徑；後續另寫契約。 |
| TC-031 | AC-031 | 研究 | 啟用才驗證輸出從關聯證據推導及文案。 |
| TC-032 | AC-032 | UI | 查 locale fallback；啟用其他語系才驗證翻譯。 |
| TC-033 | AC-033 | Scope | 審查 App 功能、資料類型及畫面入口。 |
| TC-034 | AC-034 | Architecture／Privacy | 檢查 bundle、依賴清單、路由與斷網主流程。 |
| TC-035 | AC-035 | Scope／Privacy | 檢查依賴、購買入口、資料申報與人工範圍審查。 |
| TC-036 | AC-036 | Integration／UI | MVPChecks 驗證 DC-11：合成與缺失、零與無統計分開、暫停不查詢、未宣告來源回傳 none、有無步數時 HRV 評估完全相同、不含目標或達成率字樣；UI 檢查今日頁步數列與中性缺失文字；真機另測授權後的實際統計。 |
| TC-037 | AC-037 | Integration／UI | MVPChecks 驗證呼吸率樣本的接收、最近一筆、獨立時間、缺失、暫停、不合格值與零權重；顯示文字不含判斷字樣；UI 檢查今日頁列；真機另測實際可見性。 |
| TC-038 | AC-038 | Integration／UI | 同 TC-037，另驗證百分比上限 100、HealthKit 比例換算與不含閾值或警示；真機另測錶款與地區的可見性。 |
| TC-039 | AC-039 | UI | Watch UI 測試檢查合成心率行與量測時間；payload 欄位白名單；真實來源不產生心率欄位。 |
| TC-040 | AC-040 | 單元／UI | MVPChecks 檢查每個主題的段落、來源、共同提醒與禁用字；iPhone UI 測試從今日頁開啟 HRV 說明並關閉。 |
| TC-041 | AC-041 | 單元／UI／稽核 | MVPChecks：窗口邊界、只採 Watch、排除在床與清醒、重疊合併、起訖、沒有資料為 none、顯示文字；iPhone UI：右下角顯示睡眠時長與起訖、缺資料為「暫無資料」；privacy_audit：讀取類型白名單含 sleepAnalysis，Watch 摘要不含睡眠。 |
| TC-042 | AC-042 | 單元／UI | MVPChecks：5 分鐘分桶平均、超過 15 分鐘斷開、只取今天到現在、HRV 只取今天的點、暫停為空；iPhone UI：兩個大數字、今天 0–24 時圖存在且有文字摘要、無「即時」「正常」。 |
| TC-M1-E | ADR-009 | 單元／稽核 | SDNN 情境取證（docs/30）只回傳筆數：回看窗 5 分鐘、活動中優先於靜止、時段與每日與版本與錶款統計；privacy_audit 第 8 項確認僅 Debug 且不儲存或傳輸；Release 二進位不含讀取器與畫面。 |

## 資料與判定

- Synthetic fixtures 採固定種子與跨語言同一格式，涵蓋等間隔、已知答案、缺口、取消、混來源、稀疏、重複、晚到、非有限、並行重試、時區與 DST。數學驗證使用手算向量、Python reference，公差於 Phase 2 先核准。
- Device validation 記模型／OS 大版本及匿名統計、配對狀態、測量與可見時間差、量測情境及結果。審查用樣本與截圖保留於裝置本機與核准範圍，CI 只收合成資料。
- UAT 使用三項任務：指出觀察時間和狀態、說明比較原因與限制、找出缺資料的一天。記錄能否無提示完成、錯把缺值當低負荷或心理壓力的例子與修正後結果。招募、樣本數與通過門檻事先核准。
- 驗收紀錄連結執行環境、fixture ID、commit 或文件版本、輸出、失敗處置與狀態。研究驗證與軟體測試分開登錄。
