import Foundation

// RQ-025, BR-25, DC-12 (ADR-010). What the person says they feel. Kept apart from every HRV observation.

public enum FeelingTag: String, Codable, CaseIterable, Sendable, Hashable {
    case meeting, deadline, conflict
    case poorSleep, exercise, caffeine
    case alcohol, illness, medication
    case anxious, irritable, tired

    public enum Group: String, CaseIterable, Sendable { case work, routine, body, mood }

    public var group: Group {
        switch self {
        case .meeting, .deadline, .conflict: .work
        case .poorSleep, .exercise, .caffeine: .routine
        case .alcohol, .illness, .medication: .body
        case .anxious, .irritable, .tired: .mood
        }
    }
}

public struct FeelingEntry: Codable, Equatable, Identifiable, Sendable {
    public static let levels = 1...5
    public let id: UUID
    public let recordedAt: Date
    public let level: Int
    public var tags: Set<FeelingTag>
    public let version: Int

    public init?(id: UUID = UUID(), recordedAt: Date, level: Int, tags: Set<FeelingTag> = []) {
        guard Self.levels.contains(level), recordedAt.timeIntervalSinceReferenceDate.isFinite else { return nil }
        self.id = id
        self.recordedAt = recordedAt
        self.level = level
        self.tags = tags
        self.version = 1
    }

    private enum CodingKeys: String, CodingKey { case id, recordedAt, level, tags, version }

    /// DC-12. A stored entry is validated again: a level outside 1–5 or an unknown tag is refused.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let level = try container.decode(Int.self, forKey: .level)
        guard Self.levels.contains(level) else {
            throw DecodingError.dataCorruptedError(forKey: .level, in: container, debugDescription: "level outside 1–5")
        }
        id = try container.decode(UUID.self, forKey: .id)
        recordedAt = try container.decode(Date.self, forKey: .recordedAt)
        self.level = level
        tags = try container.decode(Set<FeelingTag>.self, forKey: .tags)
        version = try container.decode(Int.self, forKey: .version)
    }
}
