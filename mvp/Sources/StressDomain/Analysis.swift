import Foundation

public enum Analysis {
    public static let specVersion = "mvp-sdnn-v1"

    // BR-07, BR-08. Freshness is derived from the measurement, not the refresh.
    public static func assess(_ target: Sample?, history: [Sample], asOf: Date, knownBy: Date,
                              calendar: Calendar, policy: ResearchPolicy?,
                              availability: Availability, paused: Bool = false,
                              storageFailed: Bool = false, historical: Bool = false) -> Assessment {
        let version = "\(specVersion)/\(policy?.version ?? "raw")"
        func result(_ status: Status, _ reason: Reason, value: Double? = nil,
                    baseline: Baseline? = nil, direction: Direction? = nil) -> Assessment {
            let id = [baseline?.version ?? version, target?.id ?? "missing", reason.rawValue, String(asOf.timeIntervalSince1970)]
                .joined(separator: "/")
            return Assessment(id: id, sampleID: target?.id, measuredAt: target?.end, calculatedAt: asOf,
                              specVersion: version, status: status, reason: reason,
                              value: value, baseline: baseline, direction: direction)
        }

        if paused { return result(.paused, .paused) }
        if availability == .sourceUnavailable { return result(.sourceUnavailable, .sourceUnavailable) }
        if storageFailed { return result(.unavailable, .storageUnavailable) }
        if availability == .unavailable { return result(.unavailable, .queryUnavailable) }
        guard availability != .noVisibleSamples, let target else {
            return result(.noVisibleSamples, .noVisibleSamples)
        }
        guard target.metric == .sdnn, target.isValid(at: knownBy), let value = target.value else {
            return result(.invalidData, .invalidData)
        }
        guard let profile = target.profile else { return result(.contextExcluded, .unsupportedSource, value: value) }
        if profile.context == .active { return result(.contextExcluded, .activeContext, value: value) }
        if profile.context == .unknown { return result(.contextExcluded, .contextUnknown, value: value) }
        guard profile.isComparable else { return result(.contextExcluded, .unsupportedSource, value: value) }
        guard let policy else { return result(.policyUnavailable, .policyUnavailable, value: value) }
        // A retrospective record is evaluated at measurement time for freshness.
        // Its actual calculation time and evidence cutoff still record this import.
        guard historical || asOf.timeIntervalSince(target.end) <= policy.freshFor else {
            return result(.stale, .stale, value: value)
        }

        guard let oldest = calendar.date(byAdding: .day, value: -policy.lookbackDays, to: target.start) else {
            return result(.policyUnavailable, .policyUnavailable, value: value)
        }
        var seen: Set<String> = []
        let eligible = history.sorted(by: byMeasurement).filter {
            $0.id != target.id && $0.metric == .sdnn && $0.profile == profile &&
            $0.end >= oldest && $0.end < target.start && $0.isValid(at: knownBy) && seen.insert($0.id).inserted
        }
        let days = Set(eligible.map { calendar.startOfDay(for: $0.end) })
        let values = eligible.compactMap(\.value).sorted()
        guard values.count >= policy.minSamples, days.count >= policy.minDays else {
            return result(.buildingBaseline, .baselineInsufficient, value: value)
        }

        let evidence = eligible.map(\.id)
        let median = quantile(values, 0.5)
        let low = quantile(values, 0.25)
        let high = quantile(values, 0.75)
        let baseline = Baseline(
            version: ([version, calendar.timeZone.identifier] + evidence).joined(separator: "/"),
            lower: low, median: median, upper: high, dayCount: days.count, evidence: evidence
        )
        guard low < high else { return result(.buildingBaseline, .baselineFlat, value: value, baseline: baseline) }
        if value < low { return result(.ready, .belowReference, value: value, baseline: baseline, direction: .below) }
        if value > high { return result(.ready, .aboveReference, value: value, baseline: baseline, direction: .above) }
        return result(.ready, .withinReference, value: value, baseline: baseline, direction: .within)
    }

    public static func byMeasurement(_ a: Sample, _ b: Sample) -> Bool {
        (a.end, a.id) < (b.end, b.id)
    }

    private static func quantile(_ sorted: [Double], _ q: Double) -> Double {
        let position = q * Double(sorted.count - 1)
        let index = Int(position)
        let lower = sorted[index]
        let upper = sorted[min(index + 1, sorted.count - 1)]
        return lower + (position - Double(index)) * (upper - lower)
    }
}

public struct TrendDay: Identifiable, Sendable {
    public let date: Date
    public let end: Date
    public let isOpen: Bool
    public let samples: [Sample]
    public var id: Date { date }
}

public enum Trends {
    public static func days(in samples: [Sample], count: Int, asOf: Date, calendar: Calendar) -> [TrendDay] {
        guard count > 0 else { return [] }
        let today = calendar.startOfDay(for: asOf)
        let eligible = samples.filter { $0.metric == .sdnn && $0.isValid(at: asOf) }
        return (0..<count).reversed().compactMap { offset in
            guard let start = calendar.date(byAdding: .day, value: -offset, to: today),
                  let end = calendar.date(byAdding: .day, value: 1, to: start) else { return nil }
            let points = eligible.filter { $0.end >= start && $0.end < end }.sorted(by: Analysis.byMeasurement)
            return TrendDay(date: start, end: end, isOpen: offset == 0, samples: points)
        }
    }
}
