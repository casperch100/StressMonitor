# 05 SNA v0.1 · Semantic Network via ArchiMate

本模型以 ArchiMate 3.2 的 Motivation、Business、Application、Technology 概念描述使用者價值、責任、輸入輸出與技術支援。Application Service 是被呼叫者使用的能力；Application Function 是實作其行為的元素。跨層授權與資料流的時間順序由 IFD 定義，模型不以箭頭位置表達順序。

## 核心視圖

```mermaid
flowchart LR
  ST01["ST01 使用者利害關係人"] --- DR01["DR01 理解近期生理狀態"]
  DR01 -. Influence .-> GO01["GO01 可解讀的個人觀察"]
  OU01["OU01 能解釋與辨認缺口"] -. Realization .-> GO01
  BA01["BA01 User"] -->|Assignment| BRL01["BRL01 個人觀察者"]
  BRL01 -->|Assignment| BP02["BP02 查看生理觀察"]
  BP02 -. Realization .-> BS01["BS01 個人健康觀察"]
  BS01 -->|Serving| BRL01
  AP01["AP01 StressMonitor"] -->|Assignment| AF05["AF05 評估與洞察"]
  AF05 -. Realization .-> AS05["AS05 評估與洞察服務"]
  AF05 -->|"Access · Read"| DO08["DO08 Personal Baseline"]
  AF05 -->|"Access · Write"| DO09["DO09 Stress Assessment"]
  DO09 -->|Composition| DO11["DO11 Stress Insight"]
  DO09 -->|Composition| DO12["DO12 Assessment Status"]
  TS01["TS01 Apple HealthKit"] -->|Serving| AF02["AF02 樣本擷取"]
  AF02 -->|"Access · Write"| DO02["DO02 HRV SDNN"]
  TS02["TS02 Local Storage"] -->|Serving| AF09["AF09 本機資料管理"]
  AS07["AS07 Today 組裝服務"] -->|Serving| BP02
```

Mermaid 為簡化視圖，只展示部分邊。關聯名稱、端點、Access 方向與完整模型以關聯表／Exchange XML 為準。Access Read 的圖形箭頭在此統一用表格中的「行為 → 資料」方向；正式 ArchiMate 表示會依讀寫調整箭頭符號。

## 元素

| ID | ArchiMate Type | 名稱 | 定義 | 責任 | 關聯 ID |
|---|---|---|---|---|---|
| ST01 | Stakeholder | 使用者 | 需要理解自身訊號的人 | 授權與判讀趨勢 | REL001、REL002、REL007 |
| ST02 | Stakeholder | 專案擁有人 | 負責產品範圍、宣稱與發布者 | 核准 Phase 與 release gate | REL003、REL004 |
| ST03 | Stakeholder | 工程與品質團隊 | 建模、實作與取證團隊 | 維護可追溯設計與驗證紀錄 | REL005、REL006 |
| DR01 | Driver | 對近期生理狀態的理解 | 原始資料較難用於日常理解 | 促成 What／Why／Trend | REL001、REL008 |
| DR02 | Driver | 敏感資料與不規則量測 | 健康隱私及樣本稀疏限制 | 促成最小化與可用性透明 | REL002、REL009 |
| GO01 | Goal | 可解讀的個人觀察 | 讓使用者理解量測相對自身歷史的意義 | 定義非醫療使用者價值 | REL003、REL005、REL008、REL010、REL016、REL018、REL020、REL026、REL028 |
| GO02 | Goal | 保有本機資料控制 | 授權、處理與保存具有清楚邊界 | 定義隱私與品質成功條件 | REL004、REL006、REL009、REL011、REL012、REL014、REL022、REL024、REL030 |
| OU01 | Outcome | 能解釋近期觀察與缺口 | 使用者能指認量測時間、比較原因及缺資料日期 | 由 UAT 任務取證 | REL010、REL039 |
| OU02 | Outcome | 健康資料留在本機 | 可離線使用並控制 App 持有的資料 | 由隱私與裝置驗收取證 | REL011、REL040 |
| P01 | Principle | 裝置端運算 | 健康資料與分析在裝置上執行 | 約束執行位置 | REL012、REL013 |
| P02 | Principle | Privacy by Design | 資料最小化及外傳隔離 | 約束存取、備份、日誌與刪除 | REL014、REL015 |
| P03 | Principle | 循證方法 | 可查證的科學依據與產品驗證 | 約束演算法選擇與發布 | REL016、REL017 |
| P04 | Principle | 可解釋性 | 每個狀態提供理由與限制 | 約束洞察與 UX | REL018、REL019 |
| P05 | Principle | 確定性 | 同一固定輸入與版本得同結果 | 約束版本、時間、排序 | REL020、REL021 |
| P06 | Principle | 零外部 API 依賴 | MVP 可完整離線 | 約束依賴及部署 | REL022、REL023 |
| P07 | Principle | 職責分離 | 領域獨立於 UI、平台與持久層 | 約束模組依賴 | REL024、REL025 |
| P08 | Principle | 一般健康應用 | 健康觀察與適切宣稱 | 約束語意與文案 | REL026、REL027 |
| P09 | Principle | 品質優先 | 資料有缺口、過期或不合格時揭露狀態 | 約束資格與分數 | REL028、REL029 |
| P10 | Principle | 可擴充性 | 以 ports 與版本支援後續能力 | 約束演進及延後實作 | REL030、REL031 |
| BA01 | BusinessActor | User | 操作者、資料主體 | 核准最小權限、查看與清除 | REL007、REL032 |
| BRL01 | BusinessRole | 個人觀察者 | 代表使用者操作健康觀察的角色 | 理解原因與資料限制 | REL032、REL033、REL034、REL037、REL038 |
| BP01 | BusinessProcess | 啟用與管理健康資料 | 請求、查看可用性及調整本機資料 | 維護授權與資料控制 | REL033、REL035、REL067、REL068 |
| BP02 | BusinessProcess | 查看生理觀察與歷史 | 閱讀最近觀察與今日／近七日趨勢 | 解釋量測與缺口 | REL034、REL036、REL069、REL070 |
| BS01 | BusinessService | 個人健康觀察 | 對使用者提供洞察與趨勢 | 實現 What／Why／Trend | REL036、REL037、REL039 |
| BS02 | BusinessService | 健康資料控制 | 提供授權、可用性與本機清除介面 | 使使用者掌握資料 | REL035、REL038、REL040 |
| AP01 | ApplicationComponent | StressMonitor iPhone App | 執行 iPhone 服務的應用元件 | 提供本機使用體驗與裝配依賴 | REL013、REL015、REL017、REL019、REL021、REL023、REL025、REL027、REL029、REL031、REL049、REL051、REL053、REL055、REL057、REL059、REL061、REL063、REL065 |
| AF01 | ApplicationFunction | 授權協調行為 | 協調系統授權與結果摘要 | 提供唯讀授權請求 | REL046、REL049、REL050 |
| AS01 | ApplicationService | 授權協調服務 | 協調系統授權與結果摘要 | 對呼叫者提供 DC-01 | REL050、REL067 |
| AF02 | ApplicationFunction | 樣本擷取行為 | 擷取並正規化 HealthKit 讀取得到的資料 | 維護範圍、游標與可用性 | REL047、REL051、REL052、REL072、REL078、REL083、REL084、REL085、REL086、REL128、REL132、REL133、REL141、REL143 |
| AS02 | ApplicationService | 樣本擷取服務 | 擷取並正規化 HealthKit 讀取得到的資料 | 對呼叫者提供 DC-02 | REL052、REL071 |
| AF03 | ApplicationFunction | 資料品質行為 | 檢查樣本與連續區段 | 傳回拒絕或資格理由 | REL053、REL054、REL087、REL088、REL089、REL090 |
| AS03 | ApplicationService | 資料品質服務 | 檢查樣本與連續區段 | 對呼叫者提供 DC-03 | REL054、REL072、REL073 |
| AF04 | ApplicationFunction | 基準建立行為 | 建立一致情境的個人版本 | 維護時間與證據分組 | REL055、REL056、REL079、REL091、REL092、REL093、REL094 |
| AS04 | ApplicationService | 基準建立服務 | 建立一致情境的個人版本 | 對呼叫者提供 DC-04 | REL056、REL074、REL075 |
| AF05 | ApplicationFunction | 評估與洞察行為 | 依狀態閘門產出觀察及解釋 | 維持可重現與分數條件 | REL057、REL058、REL073、REL074、REL080、REL095、REL096、REL097、REL098、REL099、REL100、REL101 |
| AS05 | ApplicationService | 評估與洞察服務 | 依狀態閘門產出觀察及解釋 | 對呼叫者提供 DC-05 | REL058、REL076 |
| AF06 | ApplicationFunction | 趨勢整理行為 | 查詢時段與建立可見點 | 區分缺口、圖層及版本 | REL059、REL060、REL081、REL102、REL103、REL139 |
| AS06 | ApplicationService | 趨勢整理服務 | 查詢時段與建立可見點 | 對呼叫者提供 DC-06 | REL060、REL069、REL077 |
| AF07 | ApplicationFunction | Today 組裝行為 | 組合狀態、資料時間及趨勢 | 提供今日頁資料 | REL061、REL062、REL071、REL076、REL077、REL104、REL105、REL106、REL107、REL126、REL129、REL134、REL135、REL136、REL138、REL142、REL144 |
| AS07 | ApplicationService | Today 組裝服務 | 組合狀態、資料時間及趨勢 | 對呼叫者提供 DC-07 | REL062、REL070 |
| AF08 | ApplicationFunction | Settings 組裝行為 | 組合版本、資料可用性與控制 | 發起暫停、恢復及清除 | REL063、REL064、REL075、REL082、REL108、REL109 |
| AS08 | ApplicationService | Settings 組裝服務 | 組合版本、資料可用性與控制 | 對呼叫者提供 DC-08 | REL064、REL068 |
| AF09 | ApplicationFunction | 本機資料管理行為 | 提交版本化資料與游標 | 保護快照和清除 | REL048、REL065、REL066、REL110、REL111、REL112、REL113、REL140 |
| AS09 | ApplicationService | 本機資料管理服務 | 提交版本化資料與游標 | 對呼叫者提供 DC-09 | REL066、REL078、REL079、REL080、REL081、REL082 |
| DO01 | DataObject | Health Sample | 具 provenance 的樣本 | 承載個人量測 | REL087、REL095、REL110、REL114、REL115、REL116、REL117、REL118、REL123、REL130、REL131 |
| DO02 | DataObject | HRV SDNN | Apple Health 的 SDNN 量值 | 提供 M01 主訊號 | REL083、REL091、REL114 |
| DO03 | DataObject | Heart Rate | 有時點的心率樣本 | 提供單次顯示與情境候選 | REL084、REL104、REL115 |
| DO04 | DataObject | Resting Heart Rate | 靜息心率樣本 | 提供獨立時點與脈絡 | REL085、REL105、REL116 |
| DO05 | DataObject | Heartbeat Series | beat offsets 與 gap flags | 提供 RMSSD Spike 輸入 | REL086、REL088、REL117、REL125 |
| DO06 | DataObject | HRV RMSSD | 連續合格間隔衍生量值 | 提供 M02 比較候選 | REL089、REL092、REL118、REL125 |
| DO07 | DataObject | Data Quality | 結構與比較資格結果 | 提供拒絕／限制原因 | REL090、REL093、REL096 |
| DO08 | DataObject | Personal Baseline | 同條件歷史參考的版本與分布 | 確保個人比較可追溯 | REL094、REL097、REL108、REL111、REL122 |
| DO09 | DataObject | Stress Assessment | 量測、解讀與版本的觀察快照 | 形成歷史證據 | REL098、REL102、REL106、REL112、REL119、REL120、REL121、REL122、REL123、REL124、REL127 |
| DO10 | DataObject | Stress Score | 可選的 0–100 指標 | 具閘門地傳遞相對估算 | REL099、REL119 |
| DO11 | DataObject | Stress Insight | 原因、限制及中性提示 | 支援 Why | REL100、REL120 |
| DO12 | DataObject | Assessment Status | 即時頁或歷史的資格狀態 | 傳達可用性與時效 | REL101、REL121 |
| DO13 | DataObject | Stress Trend | 含量測點、缺口與圖層 | 支援日與七日趨勢 | REL103、REL107、REL124 |
| DO14 | DataObject | Settings Snapshot | 基準、可用性、控制與版本摘要 | 支援透明與控制 | REL109、REL113 |
| DO15 | DataObject | Reference Gauge | 今日 HRV 相對個人參考範圍的位置、刻度範圍與文字等價 | 支援一眼看懂的 Today 與 Watch 主視覺，不是分數 | REL126、REL127 |
| DO16 | DataObject | Daily Steps | 當地日曆日截至查詢時間的步數累計 | 提供背景資訊，不進入評估 | REL128、REL129 |
| DO17 | DataObject | Respiratory Rate | 呼吸率樣本 | 提供獨立時點，只顯示數值與時間 | REL130、REL132、REL134 |
| DO18 | DataObject | Blood Oxygen | 血氧飽和度樣本 | 提供獨立時點，只顯示數值與時間 | REL131、REL133、REL135 |
| DO19 | DataObject | Reading Guide | 各數據的固定說明：這是什麼、怎麼看、可能影響它的事、來源與共同提醒 | 教使用者怎麼讀，不判斷好壞 | REL136、REL137 |
| DO20 | DataObject | Feeling Entry | 使用者在 iPhone 輸入的感受：時間、1–5、固定標籤 | 讓使用者對照自己的感受與 HRV，不進入評估 | REL138、REL139、REL140 |
| DO21 | DataObject | Last Night Sleep | 昨晚 Apple Watch 記錄的睡著時間加總與起訖 | 提供背景資訊，只顯示數值與時間 | REL141、REL142 |
| DO22 | DataObject | Today Day Chart | 今天 0–24 時的心率顯示點（5 分鐘平均、斷開）與 HRV 點 | 讓使用者看今天的變化，不判斷 | REL143、REL144 |
| DEV01 | Device | iPhone | 承載 iOS 與 App 的實體裝置 | 提供本機運算及呈現 | REL042、REL043 |
| DEV02 | Device | Apple Watch | 主要生理樣本來源 | 在 Apple 平台管理下記錄與同步 | REL041 |
| TF01 | TechnologyFunction | Apple Health 本機資料存取 | Apple 提供的 HealthKit 授權及資料行為 | 執行查詢與權限隔離 | REL042、REL044 |
| TF02 | TechnologyFunction | iOS 本機檔案與資料保護 | iPhone 檔案、備份規則與沙盒 | 提供受保護的持久運行環境 | REL043、REL045 |
| TS01 | TechnologyService | Apple HealthKit | 本機健康資料服務 | 提供有限讀取結果 | REL041、REL044、REL046、REL047 |
| TS02 | TechnologyService | Local Storage | App 沙盒持久儲存能力 | 提供版本與交易所需本機儲存 | REL045、REL048 |

## 關係表

| ID | 關係 | Source | Target | 語意 |
|---|---|---|---|---|
| REL001 | Association | ST01 | DR01 | 使用者關注 |
| REL002 | Association | ST01 | DR02 | 使用者關注 |
| REL003 | Association | ST02 | GO01 | 產品核准與責任 |
| REL004 | Association | ST02 | GO02 | 產品核准與責任 |
| REL005 | Association | ST03 | GO01 | 設計與驗證責任 |
| REL006 | Association | ST03 | GO02 | 設計與驗證責任 |
| REL007 | Association | ST01 | BA01 | 相同實體在不同層的觀點 |
| REL008 | Influence | DR01 | GO01 | 推動可解讀觀察 |
| REL009 | Influence | DR02 | GO02 | 推動本機隱私與限制透明 |
| REL010 | Realization | OU01 | GO01 | 可測成果落實目標 |
| REL011 | Realization | OU02 | GO02 | 可測成果落實目標 |
| REL012 | Association | P01 | GO02 | 原則約束，具體對應見技術架構 |
| REL013 | Association | P01 | AP01 | 原則約束，具體對應見技術架構 |
| REL014 | Association | P02 | GO02 | 原則約束，具體對應見技術架構 |
| REL015 | Association | P02 | AP01 | 原則約束，具體對應見技術架構 |
| REL016 | Association | P03 | GO01 | 原則約束，具體對應見技術架構 |
| REL017 | Association | P03 | AP01 | 原則約束，具體對應見技術架構 |
| REL018 | Association | P04 | GO01 | 原則約束，具體對應見技術架構 |
| REL019 | Association | P04 | AP01 | 原則約束，具體對應見技術架構 |
| REL020 | Association | P05 | GO01 | 原則約束，具體對應見技術架構 |
| REL021 | Association | P05 | AP01 | 原則約束，具體對應見技術架構 |
| REL022 | Association | P06 | GO02 | 原則約束，具體對應見技術架構 |
| REL023 | Association | P06 | AP01 | 原則約束，具體對應見技術架構 |
| REL024 | Association | P07 | GO02 | 原則約束，具體對應見技術架構 |
| REL025 | Association | P07 | AP01 | 原則約束，具體對應見技術架構 |
| REL026 | Association | P08 | GO01 | 原則約束，具體對應見技術架構 |
| REL027 | Association | P08 | AP01 | 原則約束，具體對應見技術架構 |
| REL028 | Association | P09 | GO01 | 原則約束，具體對應見技術架構 |
| REL029 | Association | P09 | AP01 | 原則約束，具體對應見技術架構 |
| REL030 | Association | P10 | GO02 | 原則約束，具體對應見技術架構 |
| REL031 | Association | P10 | AP01 | 原則約束，具體對應見技術架構 |
| REL032 | Assignment | BA01 | BRL01 | 使用者扮演角色 |
| REL033 | Assignment | BRL01 | BP01 | 角色執行互動 |
| REL034 | Assignment | BRL01 | BP02 | 角色執行互動 |
| REL035 | Realization | BP01 | BS02 | 程序實現資料控制服務 |
| REL036 | Realization | BP02 | BS01 | 程序實現觀察服務 |
| REL037 | Serving | BS01 | BRL01 | 角色取得觀察 |
| REL038 | Serving | BS02 | BRL01 | 角色取得資料控制 |
| REL039 | Association | BS01 | OU01 | 服務支持成果量測 |
| REL040 | Association | BS02 | OU02 | 服務支持成果量測 |
| REL041 | Association | DEV02 | TS01 | Apple 管理的外部資料依賴；同步詳見系統情境 |
| REL042 | Assignment | DEV01 | TF01 | 裝置執行技術行為 |
| REL043 | Assignment | DEV01 | TF02 | 裝置執行技術行為 |
| REL044 | Realization | TF01 | TS01 | 存取行為實現平台服務 |
| REL045 | Realization | TF02 | TS02 | 檔案行為實現儲存服務 |
| REL046 | Serving | TS01 | AF01 | 平台支援授權及讀取 |
| REL047 | Serving | TS01 | AF02 | 平台支援授權及讀取 |
| REL048 | Serving | TS02 | AF09 | 平台支援本機儲存 |
| REL049 | Assignment | AP01 | AF01 | 元件執行應用行為 |
| REL050 | Realization | AF01 | AS01 | 應用行為實現服務介面 |
| REL051 | Assignment | AP01 | AF02 | 元件執行應用行為 |
| REL052 | Realization | AF02 | AS02 | 應用行為實現服務介面 |
| REL053 | Assignment | AP01 | AF03 | 元件執行應用行為 |
| REL054 | Realization | AF03 | AS03 | 應用行為實現服務介面 |
| REL055 | Assignment | AP01 | AF04 | 元件執行應用行為 |
| REL056 | Realization | AF04 | AS04 | 應用行為實現服務介面 |
| REL057 | Assignment | AP01 | AF05 | 元件執行應用行為 |
| REL058 | Realization | AF05 | AS05 | 應用行為實現服務介面 |
| REL059 | Assignment | AP01 | AF06 | 元件執行應用行為 |
| REL060 | Realization | AF06 | AS06 | 應用行為實現服務介面 |
| REL061 | Assignment | AP01 | AF07 | 元件執行應用行為 |
| REL062 | Realization | AF07 | AS07 | 應用行為實現服務介面 |
| REL063 | Assignment | AP01 | AF08 | 元件執行應用行為 |
| REL064 | Realization | AF08 | AS08 | 應用行為實現服務介面 |
| REL065 | Assignment | AP01 | AF09 | 元件執行應用行為 |
| REL066 | Realization | AF09 | AS09 | 應用行為實現服務介面 |
| REL067 | Serving | AS01 | BP01 | 服務支援授權程序 |
| REL068 | Serving | AS08 | BP01 | 服務支援資料控制 |
| REL069 | Serving | AS06 | BP02 | 服務支援歷史 |
| REL070 | Serving | AS07 | BP02 | 服務支援今日觀察 |
| REL071 | Serving | AS02 | AF07 | 讀取提供 Today 更新 |
| REL072 | Serving | AS03 | AF02 | 驗證提供擷取與評估 |
| REL073 | Serving | AS03 | AF05 | 驗證提供擷取與評估 |
| REL074 | Serving | AS04 | AF05 | 基準提供評估與設定 |
| REL075 | Serving | AS04 | AF08 | 基準提供評估與設定 |
| REL076 | Serving | AS05 | AF07 | 評估與洞察交給 Today |
| REL077 | Serving | AS06 | AF07 | 趨勢交給 Today |
| REL078 | Serving | AS09 | AF02 | 服務提供持久快照 |
| REL079 | Serving | AS09 | AF04 | 服務提供持久快照 |
| REL080 | Serving | AS09 | AF05 | 服務提供持久快照 |
| REL081 | Serving | AS09 | AF06 | 服務提供持久快照 |
| REL082 | Serving | AS09 | AF08 | 服務提供持久快照 |
| REL083 | Access Write | AF02 | DO02 | 取得與正規化 |
| REL084 | Access Write | AF02 | DO03 | 取得與正規化 |
| REL085 | Access Write | AF02 | DO04 | 取得與正規化 |
| REL086 | Access Write | AF02 | DO05 | 取得與正規化 |
| REL087 | Access Read | AF03 | DO01 | 驗證輸入 |
| REL088 | Access Read | AF03 | DO05 | 驗證輸入 |
| REL089 | Access Write | AF03 | DO06 | 衍生研究或品質結果 |
| REL090 | Access Write | AF03 | DO07 | 衍生研究或品質結果 |
| REL091 | Access Read | AF04 | DO02 | 取得有效歷史 |
| REL092 | Access Read | AF04 | DO06 | 取得有效歷史 |
| REL093 | Access Read | AF04 | DO07 | 取得有效歷史 |
| REL094 | Access Write | AF04 | DO08 | 建立個人基準 |
| REL095 | Access Read | AF05 | DO01 | 比較與資格判定 |
| REL096 | Access Read | AF05 | DO07 | 比較與資格判定 |
| REL097 | Access Read | AF05 | DO08 | 比較與資格判定 |
| REL098 | Access Write | AF05 | DO09 | 輸出觀察與狀態 |
| REL099 | Access Write | AF05 | DO10 | 輸出觀察與狀態 |
| REL100 | Access Write | AF05 | DO11 | 輸出觀察與狀態 |
| REL101 | Access Write | AF05 | DO12 | 輸出觀察與狀態 |
| REL102 | Access Read | AF06 | DO09 | 查詢歷史快照 |
| REL103 | Access Write | AF06 | DO13 | 輸出趨勢 |
| REL104 | Access Read | AF07 | DO03 | 組合 Today |
| REL105 | Access Read | AF07 | DO04 | 組合 Today |
| REL106 | Access Read | AF07 | DO09 | 組合 Today |
| REL107 | Access Read | AF07 | DO13 | 組合 Today |
| REL108 | Access Read | AF08 | DO08 | 設定顯示基準摘要 |
| REL109 | Access Write | AF08 | DO14 | 輸出設定摘要 |
| REL110 | Access ReadWrite | AF09 | DO01 | 本機資料持久化 |
| REL111 | Access ReadWrite | AF09 | DO08 | 本機資料持久化 |
| REL112 | Access ReadWrite | AF09 | DO09 | 本機資料持久化 |
| REL113 | Access ReadWrite | AF09 | DO14 | 本機資料持久化 |
| REL114 | Specialization | DO02 | DO01 | 特定型別的健康資料 |
| REL115 | Specialization | DO03 | DO01 | 特定型別的健康資料 |
| REL116 | Specialization | DO04 | DO01 | 特定型別的健康資料 |
| REL117 | Specialization | DO05 | DO01 | 特定型別的健康資料 |
| REL118 | Specialization | DO06 | DO01 | 特定型別的健康資料 |
| REL119 | Composition | DO09 | DO10 | 評估包含選用分數、洞察與狀態 |
| REL120 | Composition | DO09 | DO11 | 評估包含選用分數、洞察與狀態 |
| REL121 | Composition | DO09 | DO12 | 評估包含選用分數、洞察與狀態 |
| REL122 | Association | DO09 | DO08 | 依版本及來源追溯 |
| REL123 | Association | DO09 | DO01 | 依版本及來源追溯 |
| REL124 | Association | DO13 | DO09 | 趨勢引用評估 |
| REL125 | Association | DO06 | DO05 | 衍生來源追溯 |
| REL126 | Access Write | AF07 | DO15 | 組合範圍儀表 |
| REL127 | Association | DO15 | DO09 | 儀表引用評估與基準 |
| REL128 | Access Write | AF02 | DO16 | 擷取今日步數 |
| REL129 | Access Read | AF07 | DO16 | 組合 Today |
| REL130 | Specialization | DO17 | DO01 | 特定型別的健康資料 |
| REL131 | Specialization | DO18 | DO01 | 特定型別的健康資料 |
| REL132 | Access Write | AF02 | DO17 | 取得與正規化 |
| REL133 | Access Write | AF02 | DO18 | 取得與正規化 |
| REL134 | Access Read | AF07 | DO17 | 組合 Today |
| REL135 | Access Read | AF07 | DO18 | 組合 Today |
| REL136 | Access Read | AF07 | DO19 | 今日頁開啟說明 |
| REL137 | Access Read | AS08 | DO19 | 設定頁開啟說明 |
| REL138 | Access Write | AF07 | DO20 | 今日頁記錄感受 |
| REL139 | Access Read | AF06 | DO20 | 趨勢圖顯示感受時間軸 |
| REL140 | Access Write | AF09 | DO20 | 本機保存與清除 |
| REL141 | Access Write | AF02 | DO21 | 取得並依 BR-26 整理 |
| REL142 | Access Read | AF07 | DO21 | 組合 Today |
| REL143 | Access Write | AF02 | DO22 | 讀取今天的心率並依 BR-27 整理 |
| REL144 | Access Read | AF07 | DO22 | 組合 Today |

## 模型與規範檢查

- Assignment 由執行元素指向責任角色或其行為，Realization 由具體行為／成果指向所實現的服務／目標。Serving 由服務提供者指向使用服務的角色或行為。
- Access 標記讀寫模式，Assessment 的三項構成物件表達 Composition。來源引用、跨層角色對應及外部 Watch 依賴以 Association 表達，不冒充實作或資料協定。
- [Exchange 模型](stressmonitor-sna-v0.1.xml) 使用 The Open Group Model Exchange 3.1 schema，模型語意以 ArchiMate 3.2 為準。在 Archi 可使用匯入 Open Exchange XML；元素與關聯置於模型樹，Mermaid 負責圖面。以 Archi 3.2 關聯矩陣核對 135 條關聯與其型別／方向，並以 Model Exchange 3.1 XSD 驗證通過。尚未在圖形建模工具實際匯入。規範與可用工具來源見 [REF-M01／M02](19-references.md#建模)。
