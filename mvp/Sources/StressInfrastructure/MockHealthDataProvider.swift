import Foundation
import StressDomain
import StressApplication

public struct MockHealthDataProvider: HealthDataProvider {
    public enum Scenario: Sendable { case typical, missing, stale, invalid, active, queryError }

    private let scenario: Scenario
    private let fixedCalendar: Calendar?

    public init(scenario: Scenario = .typical, calendar: Calendar? = nil) {
        self.scenario = scenario
        self.fixedCalendar = calendar
    }

    public var provenance: DataProvenance { .synthetic }

    public func authorize() async -> Access { .completed }

    /// BR-27. A repeatable synthetic heart rate every 10 minutes since midnight, with a gap from 07:00 to 07:40.
    public func todayHeartRate(dayStart: Date, asOf: Date) async -> [TimedValue] {
        if scenario == .missing || scenario == .queryError { return [] }
        var values: [TimedValue] = []
        var time = dayStart
        while time <= asOf {
            let hour = time.timeIntervalSince(dayStart) / 3_600
            if !(7.0..<7.67).contains(hour) {
                let base = hour < 6.5 ? 56 + 3 * sin(hour) : 70 + 6 * sin(hour * 1.7)
                values.append(TimedValue(time: time, value: (base * 10).rounded() / 10))
            }
            time = time.addingTimeInterval(600)
        }
        return values
    }

    /// BR-26. A repeatable synthetic night from the Watch: 23:50–06:30 with ten minutes awake (6 h 30 m asleep).
    public func lastNightSleep(asOf: Date, calendar: Calendar) async -> SleepReading {
        if scenario == .missing || scenario == .queryError { return .none }
        let today = calendar.startOfDay(for: asOf)
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
              let start = calendar.date(bySettingHour: 23, minute: 50, second: 0, of: yesterday),
              let awakeStart = calendar.date(bySettingHour: 3, minute: 10, second: 0, of: today),
              let awakeEnd = calendar.date(bySettingHour: 3, minute: 20, second: 0, of: today),
              let end = calendar.date(bySettingHour: 6, minute: 30, second: 0, of: today),
              end <= asOf else { return .none }
        let night = SleepNight.lastNight([
            SleepSegment(start: start, end: awakeStart, stage: .asleep, fromWatch: true),
            SleepSegment(start: awakeStart, end: awakeEnd, stage: .awake, fromWatch: true),
            SleepSegment(start: awakeEnd, end: end, stage: .asleep, fromWatch: true),
        ], asOf: asOf, calendar: calendar)
        return night.map(SleepReading.night) ?? .none
    }

    /// A repeatable synthetic count: 9,600 steps spread evenly over the local day, in tens.
    public func dailySteps(dayStart: Date, asOf: Date) async -> StepsReading {
        if scenario == .missing || scenario == .queryError { return .none }
        let elapsed = max(0, min(asOf.timeIntervalSince(dayStart), 86_400))
        return .count(Int(elapsed / 86_400 * 9_600) / 10 * 10, asOf: asOf)
    }

    public func read(since: Date, asOf: Date, cursors: [Metric: Cursor]) async -> [Metric: Batch] {
        if scenario == .missing { return Dictionary(uniqueKeysWithValues: Metric.allCases.map { ($0, Batch(.noVisibleSamples)) }) }
        if scenario == .queryError { return Dictionary(uniqueKeysWithValues: Metric.allCases.map { ($0, Batch(.unavailable)) }) }

        var calendar = fixedCalendar ?? Calendar(identifier: .gregorian)
        if fixedCalendar == nil { calendar.timeZone = .autoupdatingCurrent }
        let bucket = (asOf.timeIntervalSince1970 / 900).rounded(.down) * 900
        let latest = Date(timeIntervalSince1970: bucket - (scenario == .stale ? 3 * 3_600 : 300))
        let profile = Profile(source: "synthetic-watch", protocolID: "fixture-v1", context: .rest, durationGroup: "short")

        func sample(_ metric: Metric, _ value: Double, end: Date, context: Context = .rest) -> Sample {
            let key = Profile(source: profile.source, protocolID: profile.protocolID, context: context, durationGroup: profile.durationGroup)
            return Sample(id: "mock/\(metric.rawValue)/\(end.timeIntervalSince1970)",
                          metric: metric, value: value, unit: metric.unit,
                          start: end.addingTimeInterval(-60), end: end, observedAt: end.addingTimeInterval(15), profile: key)
        }
        let history: [(Int, Double)] = [(-18, 28), (-12, 36), (-8, 42), (-6, 53), (-4, 51), (-2, 38), (-1, 48)]
        var hrv = history.compactMap { day, value in
            calendar.date(byAdding: .day, value: day, to: latest).map { sample(.sdnn, value, end: $0) }
        }
        hrv.append(sample(.sdnn, 40, end: latest.addingTimeInterval(-100 * 60)))
        hrv.append(sample(.sdnn, 47, end: latest.addingTimeInterval(-50 * 60)))
        let target = sample(.sdnn, scenario == .invalid ? -1 : 43, end: latest, context: scenario == .active ? .active : .rest)
        hrv.append(target)
        let heart = sample(.heartRate, 68, end: latest.addingTimeInterval(-120))
        let resting = sample(.restingHeartRate, 56, end: latest.addingTimeInterval(-3_600))
        let breathing = sample(.respiratoryRate, 15, end: latest.addingTimeInterval(-6 * 3_600))
        let oxygen = sample(.oxygenSaturation, 97, end: latest.addingTimeInterval(-90 * 60))
        return [
            .sdnn: Batch(.observed, samples: hrv.filter { $0.end >= since }, latestID: target.id),
            .heartRate: Batch(.observed, samples: [heart], latestID: heart.id),
            .restingHeartRate: Batch(.observed, samples: [resting], latestID: resting.id),
            .respiratoryRate: Batch(.observed, samples: [breathing], latestID: breathing.id),
            .oxygenSaturation: Batch(.observed, samples: [oxygen], latestID: oxygen.id),
            .heartbeatSeries: Batch(.observed, series: SeriesEvidence(
                beats: 48, gapCount: 1, longestSegment: 28, sampleID: "mock/heartbeat/\(bucket)",
                measuredAt: latest, observedAt: asOf
            )),
        ]
    }
}
