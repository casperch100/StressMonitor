# 08 Data Contracts v0.1

契約為 Phase 0 設計；`?` 為 nullable，`[]` 可空。輸入邊界用 UTC instant（儲存絕對時間，序列化用 ISO 8601），顯示用查詢者 time zone 與 Gregorian calendar。`DateInterval` 在此採 `[start,end)`，索引窗與顯示依量測結束時間選點；基準另外排除相交的目標／未來資料。`Double` 應有限，單位不可由字串猜測。使用者、時鐘、排序、版本與時區規則都由可測的輸入明示。

## 共用型別

| 型別 | 欄位、單位與規則 |
|---|---|
| Sample | `id: UUID, metric: sdnn/hr/rhr/rmssd, value: Double, unit: ms/bpm, startAt/endAt/observedAt: Instant, sourceGroup: String?, protocolGroup: String?, context: Context, durationGroup: String?`。`Context = rest / mindful / sleep / active / postExercise / unknown`，依有來源證據的政策判定。RMSSD 衍生用 deterministic ID 與父來源必要關聯。 |
| BeatSeries | `id: UUID, startAt/endAt/observedAt: Instant, sourceGroup: String?, context: Context, beats: [{ offset: Double 秒, precededByGap: Bool }]`，offset 單調且在樣本有效窗口內，允許首點零。 |
| Quality | `structural: valid/invalid, comparable: Bool, reasons: [ReasonCode], usableSegment: TimeRange?, intervalCount: Int?, adjacentPairCount: Int?`。扣除 gap、異常與跨區段鄰接，三個 nullable 欄限可適用時填。 |
| Policy | `specVersion, qualityPolicyVersion, calendarPolicyVersion: String, evaluatedAt: Instant, zoneID: String`。自然時刻由呼叫者注入；計算、查詢與顯示各自的 as-of 語意以服務欄位定義。 |
| Baseline | `versionID: String, key: MeasurementKey, window: TimeRange, evidenceIDs: [String], sampleCount/dayCount: Int, lower/center/upper: Double, unit: ms, builtAt: Instant, rulesVersion: String`。有限且 `lower <= center <= upper`；窗、來源、基準資料與規則綁定。 |
| Assessment | `id: String, metric: Metric?, status: AssessmentStatus, observedValue: Double?, comparison: below/within/above?, score: Int?, reasons: [ReasonCode], measuredStartAt/measuredAt: Instant?, calculatedAt: Instant, baselineVersion: String?, specVersion: String, evidenceIDs: [String]`。有樣本時 measuredAt 為樣本 endAt。歷史狀態可附撤下／替代資訊。 |
| TrendPoint | `measuredAt: Instant?, dayStart: Instant, state: point/gap/dayOpen, value: Double?, unit: ms/index?, assessmentID: String?, seriesKey: String?, breakBefore: Bool`。日曆標記使用 dayStart，只有測量點有 measuredAt。 |
| Observation | `availability: observed/noVisibleSamples/unknown/unavailable/error/paused, lastAttemptAt: Instant?, latestMeasuredAt: Instant?`。只代表該次可見資料。 |
| ReasonCode | `noVisibleSamples, baselineInsufficient, policyInactive, sampleStale, implausible, contextUnknown, activeContext, unsupportedSource, gap, scoreDisabled, belowReference, withinReference, aboveReference, storeUnavailable, queryFailed, paused` 等；固定排序且可當本機字串 key。 |

## Service I/O

| ID／Service | Input、時間 | Output、時間與 nullable | 驗證及錯誤 |
|---|---|---|---|
| DC-01／AS01 授權 | `requestedAt: Instant, readTypes: Set<SDNN,HR,RHR,HeartbeatSeries,Steps,RespiratoryRate,OxygenSaturation>` | `requestOutcome: completed/failed/cancelled/unsupported, checkedAt: Instant, preferencesNote: String?` | 系統可用、四種類型 allowlist、空 write set；完成回呼不代表任何讀權限。以後續 DC-02 可用性投影。 |
| DC-02／AS02 擷取 | `range: TimeRange, cursorByType: Map<Type,OpaqueCursor>?, asOf: Instant, policy` | 按類型輸出 `{ samples: [Sample], series: [BeatSeries], removedIDs: [UUID], proposedCursor: Cursor?, queryScope: fullSnapshot/incremental, observation: Observation, failedIssue: ErrorCode? }`；各樣本保留原量測時間。 | 系統查詢逾時／取消／失敗各自回報；系列以終止狀態收集完整結果。失敗類型不提交 anchor，也不默默改寫已存快照；空結果不可判讀拒絕。增量零筆只代表這次沒有回傳增刪，必須保留前次快照與時間；資料可用性由獨立有界查詢及既存紀錄的 provenance 投影。 |
| DC-03／AS03 驗證 | `sample: Sample?` 或 `series: BeatSeries?` 恰一；`policy, knownEvidenceIDs[]` | `quality: Quality, normalized: Sample?, derivedCandidate: Sample?, checkedAt: Instant`。 | 拒絕型別／單位錯、非有限、負值（HR／RHR 必須正值）、不合格時間或次序；保留 gap 與拒絕原因。未知生理閾值留在待核准政策。 |
| DC-04／AS04 基準 | `target: Sample, candidates: [Sample], historyWindow: TimeRange, policy` | `status: ready/insufficient/policyUnavailable, baseline: Baseline?, eligibleCounts, builtAt: Instant` | 只允許 key 相符且候選 endAt 早於目標 startAt，並屬當期可見的快照；依版本化 day／sample 資料要求；缺參數／資料則 null。排序穩定並納入證據摘要。 |
| DC-05／AS05 評估 | `target: Sample?, quality: Quality?, baseline: Baseline?, hr/rhr: Sample?, policy, actualFailure: ErrorCode?` | `assessment: Assessment`；`AssessmentStatus = ready / noVisibleSamples / buildingBaseline / stale / invalidData / contextExcluded / policyUnavailable / sourceUnavailable / paused / unavailable`。 | 狀態順序見 BR-07；只有合格且已核准規格輸出 score。過期評估的最新投影為 null；既存歷史快照保留。 |
| DC-06／AS06 趨勢 | `span: today/last7Days, zoneID, selectedAt: Instant, visibleSnapshotID: String` | `{ range, points: [TrendPoint], assessmentIDs: [String], generatedAt: Instant, status }`；超過查詢快照的未觀測時間不製造點。 | calendar.addDays 處理 DST，按 measuredAt／穩定 ID 排；遇 DB 失敗回傳 unavailable，零值只在有效來源出現。 |
| DC-07／AS07 Today | `refreshRequested, asOf: Instant, zoneID` | `{ steps: StepsReading（DC-11）, respiratory: Sample?, oxygen: Sample?（BR-21）, current: Assessment?, lastMeasuredAt: Instant?, hr: Sample?, rhr: Sample?, today: TrendResult?, dataState: Observation, lastSuccessfulSyncAt: Instant? }` | 區分讀取失敗、舊快照與過期；UI 不把快照標示為已更新。兩種模式都在切換進入與回到前景時讀取（IFD-05 Trigger、技術架構「前景刷新是常態」）；Apple 健康模式以 `lastSuccessfulSyncAt` 顯示上次成功讀取時間。監測路徑以 M01 為首選，HR/RHR 可分別缺失。 |
| DC-08／AS08 Settings | `action: read/requestAuthorization/pause/resume/clearLocal, requestedAt: Instant` | `{ baselineSummaries: [BaselineSummary], dataStates: Map<Type,Observation>, privacyMode, displaySpecVersion, appVersion, generatedAt: Instant, lastSyncAt: Instant? }` | 暫停與清除可見且支援確認；清除後預設暫停自動匯入，手動恢復才重新讀取。錯誤顯示清除未成功。 |
| DC-09／AS09 本機資料 | `transactionID, additions/deletions, baseline/assessment versions, cursors, expectedStoreRevision, requestedAt: Instant` 或 bounded snapshot query／清除命令 | `{ storeRevision, committedAt: Instant?, committedSnapshotID: String?, error: ErrorCode? }` 或不可變快照、空結果及受保護狀態。 | transaction／部分型別策略見 BR-17。鎖定、revision 衝突及磁碟錯誤均不前移該交易 cursor；只有成功回傳 committedAt。 |
| DC-10／AS07 範圍儀表 | `current: Assessment, asOf: Instant`（同 DC-07 的 current） | `{ mode: within / above / below / noBaseline / stale / hidden, value: Double?, lower: Double?, upper: Double?, median: Double?, domain: ClosedRange<Double>, position(v) → 0…1, spoken: String }` | status 為 ready 且有 baseline 時依 direction 輸出 within／above／below；stale 輸出 stale（空心標記，仍可帶範圍帶）；buildingBaseline、policyUnavailable 有量值但無範圍時輸出 noBaseline；其餘狀態與無量值輸出 hidden。domain 取 `min(value, lower) − pad` 至 `max(value, upper) + pad`，`pad = max(0.75 × (upper − lower), 4)` ms；無範圍時為 value ± 15 ms；position 夾在 0…1。不是 0–100，不輸出百分比、分數或新數值。spoken 為「HRV 量值毫秒，平常範圍 lower 到 upper 毫秒」或「還沒有可比較的平常範圍」。純函式，由 StressPresentation 提供。 |
| DC-11／AS02 今日步數 | `dayStart: Instant, asOf: Instant`（當地日曆日起點與查詢時間） | `StepsReading = none / count(Int, asOf: Instant)` | HealthKit 以 `stepCount` 在 `[dayStart, asOf]` 取累計和，結果取整為非負整數。沒有可見統計、查詢失敗、未授權或暫停都回傳 none，不回傳 0；provider 未宣告支援也回傳 none。不寫入快照、不進入評估或基準，不輸出目標或達成率。合成 provider 以當日已過時間線性產生固定範例，來源標為合成（BR-14）。 |
| DC-12／AS09 感受紀錄 | `FeelingEntry { id: UUID, recordedAt: Instant, level: 1...5, tags: Set<FeelingTag>, version: Int }`；`FeelingTag` 為固定清單（meeting、deadline、conflict、poorSleep、exercise、caffeine、alcohol、illness、medication、anxious、irritable、tired） | 新增、修改同一筆的數字或標籤、刪除單筆、清除全部；冷卻 180 秒內不新增；依 `[週起點, asOf]` 查詢 | 只存在 iPhone 本機（BR-25）；不寫入 HealthKit、不進 Watch payload；level 不在 1–5 或標籤不在清單時拒絕。 |
| DC-13／AS02 昨晚睡眠 | `asOf: Instant, zoneID` | `SleepReading = none / night(asleep: Duration, start: Instant, end: Instant)` | HealthKit `sleepAnalysis` 依 BR-26 篩選、合併與加總；查詢失敗、未授權或沒有睡著片段皆為 none。 |
| DC-14／AS07 今天 0–24 時 | `dayStart: Instant, asOf: Instant` | `DayChart { heart: [DayPoint(time, bpm, segment)], hrv: [DayPoint(time, ms)] }` | 心率來自 HealthKit 今天的樣本（即時、不儲存），HRV 來自今天的 SDNN 樣本；依 BR-27 分桶與斷開。 |

誤差、重試與版本原則見 [BR](09-business-rules.md) 及 [技術架構](12-technical-architecture.md)。資料存取 SLA、數值生理範圍、視窗、基準與 freshness 皆待證據核准。
