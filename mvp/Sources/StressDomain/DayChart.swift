import Foundation

// RQ-042, BR-27, DC-14 (ADR-014). Today's 0–24 h chart data. Display rules only; nothing here feeds an assessment.

public struct TimedValue: Equatable, Sendable {
    public let time: Date
    public let value: Double
    public init(time: Date, value: Double) {
        self.time = time
        self.value = value
    }
}

public struct DayPoint: Equatable, Sendable, Identifiable {
    public var id: Date { time }
    public let time: Date
    public let value: Double
    /// Points with the same segment are joined; a new segment starts after a gap (heart rate only).
    public let segment: Int
}

public struct DayChartData: Equatable, Sendable {
    public let heart: [DayPoint]
    public let hrv: [DayPoint]
    public static let empty = DayChartData(heart: [], hrv: [])
    public init(heart: [DayPoint], hrv: [DayPoint]) {
        self.heart = heart
        self.hrv = hrv
    }
}

public enum DayChart {
    /// BR-27 (2). Heart rate is averaged per 5 minutes for display, and the line breaks after 15 minutes without data.
    public static let bucket: TimeInterval = 300
    public static let gap: TimeInterval = 900

    public static func heartLine(_ samples: [TimedValue], dayStart: Date, asOf: Date) -> [DayPoint] {
        var sums: [Int: (total: Double, count: Int)] = [:]
        for sample in samples where sample.value.isFinite && sample.value > 0 && sample.time >= dayStart && sample.time <= asOf {
            let index = Int(sample.time.timeIntervalSince(dayStart) / bucket)
            let current = sums[index] ?? (0, 0)
            sums[index] = (current.total + sample.value, current.count + 1)
        }
        var points: [DayPoint] = []
        var segment = 0
        for index in sums.keys.sorted() {
            guard let sum = sums[index] else { continue }
            let time = min(dayStart.addingTimeInterval(Double(index) * bucket + bucket / 2), asOf)
            if let last = points.last, time.timeIntervalSince(last.time) > gap { segment += 1 }
            points.append(DayPoint(time: time, value: sum.total / Double(sum.count), segment: segment))
        }
        return points
    }

    /// BR-27 (3). Today's HRV measurements as points, never joined.
    public static func hrvPoints(_ samples: [Sample], dayStart: Date, asOf: Date) -> [DayPoint] {
        samples
            .filter { $0.metric == .sdnn && $0.end >= dayStart && $0.end <= asOf }
            .compactMap { sample in sample.value.flatMap { $0.isFinite ? DayPoint(time: sample.end, value: $0, segment: 0) : nil } }
            .sorted { $0.time < $1.time }
    }
}
