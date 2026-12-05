# ADR-005 · 簡化 Clean Architecture

**狀態**　設計已採用。**追溯**　RQ-017、RQ-020。

以單一 App、Pure Swift Domain 與以用例為邊界的 ports 為起點。選擇原因是健康邏輯需不依賴 HealthKit 與 UI 可測，前景與合成來源共用 use case。大型多套件系統會增加編譯及維護成本，待新增領域及實際耦合問題再拆分。

新版本與時間由使用案例明確輸入；Adapter 僅映射平台物件。SNA 的 Application Service 對應行為介面，程式毋須為每個模型另建框架。Phase 3 用依賴檢查和最小 Domain target 驗收。
