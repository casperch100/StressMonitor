import Foundation

// RQ-041, BR-26, DC-13 (ADR-013). Last night's sleep from the public sleep records: a duration and a span only.

public enum SleepStage: String, Codable, Sendable { case asleep, inBed, awake }

public struct SleepSegment: Equatable, Sendable {
    public let start: Date
    public let end: Date
    public let stage: SleepStage
    /// BR-26 (2). Only records whose source device is an Apple Watch count.
    public let fromWatch: Bool

    public init(start: Date, end: Date, stage: SleepStage, fromWatch: Bool) {
        self.start = start
        self.end = end
        self.stage = stage
        self.fromWatch = fromWatch
    }
}

public struct SleepNight: Equatable, Sendable {
    /// Seconds asleep, overlaps merged.
    public let asleep: TimeInterval
    public let start: Date
    public let end: Date

    /// BR-26 (3). From 18:00 the day before to 12:00 on the day of `asOf`, local to `calendar`.
    public static func window(asOf: Date, calendar: Calendar) -> (start: Date, end: Date)? {
        let today = calendar.startOfDay(for: asOf)
        guard let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: today),
              let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
              let evening = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: yesterday) else { return nil }
        return (evening, noon)
    }

    public static func lastNight(_ segments: [SleepSegment], asOf: Date, calendar: Calendar) -> SleepNight? {
        guard let window = window(asOf: asOf, calendar: calendar) else { return nil }
        // BR-26 (2), (4): Watch records of sleep only, clipped to the window.
        let clipped = segments
            .filter { $0.fromWatch && $0.stage == .asleep && $0.end > $0.start }
            .compactMap { segment -> (Date, Date)? in
                let start = max(segment.start, window.start), end = min(segment.end, window.end)
                return end > start ? (start, end) : nil
            }
            .sorted { $0.0 < $1.0 }
        // BR-26 (5): merge overlaps before adding up.
        var merged: [(Date, Date)] = []
        for (start, end) in clipped {
            if let last = merged.last, start <= last.1 {
                merged[merged.count - 1].1 = max(last.1, end)
            } else {
                merged.append((start, end))
            }
        }
        guard let first = merged.first, let last = merged.last else { return nil }
        let total = merged.reduce(0) { $0 + $1.1.timeIntervalSince($1.0) }
        return SleepNight(asleep: total, start: first.0, end: last.1)
    }
}
