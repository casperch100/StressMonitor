import Foundation
import StressDomain

/// DC-12. Where feelings are kept. The only implementation stays on the iPhone (BR-25).
public protocol FeelingStore: Sendable {
    func load() throws -> [FeelingEntry]
    func save(_ entries: [FeelingEntry]) throws
}

/// RQ-025, BR-25 (ADR-010). Records, tags, deletes and clears feelings. It never reads or writes HRV,
/// never feeds an assessment and has no path to HealthKit or the Watch.
public actor FeelingLog {
    private let store: FeelingStore

    public init(store: FeelingStore) { self.store = store }

    public func entries() throws -> [FeelingEntry] {
        try store.load().sorted { $0.recordedAt < $1.recordedAt }
    }

    public func entries(from start: Date, to end: Date) throws -> [FeelingEntry] {
        try entries().filter { $0.recordedAt >= start && $0.recordedAt <= end }
    }

    /// Tapping a level saves at once. An invalid level stores nothing.
    @discardableResult
    public func record(level: Int, at date: Date) throws -> FeelingEntry? {
        guard let entry = FeelingEntry(recordedAt: date, level: level) else { return nil }
        try store.save(try store.load() + [entry])
        return entry
    }

    /// BR-25. Editing within the cooldown changes the same entry's level; its id and time stay.
    @discardableResult
    public func updateLevel(_ level: Int, for id: UUID) throws -> FeelingEntry? {
        var all = try store.load()
        guard let index = all.firstIndex(where: { $0.id == id }),
              let edited = FeelingEntry(id: id, recordedAt: all[index].recordedAt, level: level, tags: all[index].tags) else { return nil }
        all[index] = edited
        try store.save(all)
        return edited
    }

    public func setTags(_ tags: Set<FeelingTag>, for id: UUID) throws {
        var all = try store.load()
        guard let index = all.firstIndex(where: { $0.id == id }) else { return }
        all[index].tags = tags
        try store.save(all)
    }

    public func delete(_ id: UUID) throws {
        try store.save(try store.load().filter { $0.id != id })
    }

    public func clear() throws {
        try store.save([])
    }
}

/// BR-25 (2026-12-13). After an entry, the 1–5 buttons stay hidden for three minutes so one moment is one entry.
/// An interface rule against double entries, not a health parameter.
public enum FeelingCooldown {
    public static let seconds: TimeInterval = 180

    public static func isActive(latest: Date?, now: Date) -> Bool {
        guard let latest else { return false }
        let elapsed = now.timeIntervalSince(latest)
        return elapsed >= 0 && elapsed < seconds
    }
}
