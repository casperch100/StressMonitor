# ADR-003 · 版本化本機資料與持久層

**狀態**　版本化保存為已採用約束；Phase 3 採版號化的原子 JSON 快照。iOS 保護與備份需真機驗證，正式保留政策待 DEC-05。**追溯**　RQ-007、RQ-013、RQ-016、RQ-018。

評估採不可變版本與穩定證據關聯。論及刪除時需要找出依賴的 baseline 與 assessments；可用狀態和測量時間分開。儲存須支援交易內的 cursor、idempotent upsert、備份排除與 lock handling，並可驗證本機清除。完整心跳序列僅在記憶體中處理。

Phase 3 使用 Foundation JSON 與單一原子檔案，使量測、衍生歷史、暫停偏好及 cursor 一起提交。此做法可在目前 macOS 工具下受測，也符合單一手機及有限資料的 MVP 路徑。暫不選 SwiftData、Core Data 或 SQLite。等真機資料量、遷移或查詢需求取得證據後重評。真機保護與備份仍待 SPK-08，保存週期待 DEC-05。見 [Phase 3 實作與測試](../22-phase3-mvp.md)。
