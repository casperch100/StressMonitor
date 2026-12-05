# ADR-003 · 版本化本機資料與持久層

**狀態**　版本化保存為已採用約束；引擎及保留政策待 SPK-08 與 DEC-05。**追溯**　RQ-007、RQ-013、RQ-016、RQ-018。

評估採不可變版本與穩定證據關聯。論及刪除時需要找出依賴的 baseline 與 assessments；可用狀態和測量時間分開。儲存須支援交易內的 cursor、idempotent upsert、備份排除與 lock handling，並可驗證本機清除。完整心跳序列僅在記憶體中處理。

優先測 SwiftData 的交易、migration、保護與保留。若滿足需求即選用；否則比較 Core Data 與小型 SQLite。鎖定最低 iOS 後重評。資料保存天數、顯式來源資料刪除處理與清除操作依契約與批准內容調整。
