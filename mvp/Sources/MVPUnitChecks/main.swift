import Foundation
import StressDomain

private struct CheckFailure: Error, CustomStringConvertible {
    let description: String
}

private func require(_ condition: Bool, _ context: String, line: UInt = #line) throws {
    if !condition { throw CheckFailure(description: "\(context) at line \(line)") }
}

private let time = Date(timeIntervalSince1970: 1_788_785_400)
private let calendar: Calendar = {
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(secondsFromGMT: 0)!
    return utc
}()
private let profile = Profile(source: "fixture-watch", protocolID: "fixture-v1", context: .rest, durationGroup: "short")

private func row(_ id: String, metric: Metric = .sdnn, value: Double = 25, unit: String? = nil,
                 end: Date = time.addingTimeInterval(-10), start: Date? = nil, observed: Date? = nil,
                 profile: Profile? = profile) -> Sample {
    Sample(id: id, metric: metric, value: value, unit: unit ?? metric.unit,
           start: start ?? end.addingTimeInterval(-5), end: end,
           observedAt: observed ?? end.addingTimeInterval(1), profile: profile)
}

private func assess(_ sample: Sample?, history: [Sample] = [], asOf: Date = time, knownBy: Date = time,
                    availability: Availability = .observed, policy: ResearchPolicy? = .synthetic,
                    paused: Bool = false, storageFailed: Bool = false) -> Assessment {
    Analysis.assess(sample, history: history, asOf: asOf, knownBy: knownBy,
                    calendar: calendar, policy: policy, availability: availability,
                    paused: paused, storageFailed: storageFailed)
}

private func structuralQuality() throws {
    for value in [Double.nan, .infinity, -.infinity, -1] {
        try require(!row("invalid", value: value).isValid(at: time), "reject invalid SDNN")
    }
    try require(row("zero", value: 0).isValid(at: time), "measured zero SDNN remains valid")
    try require(!row("bad-unit", unit: "bpm").isValid(at: time), "reject wrong units")
    try require(!row("", value: 25).isValid(at: time), "require stable identifier")
    try require(!row("hr", metric: .heartRate, value: 0).isValid(at: time), "reject zero HR")
    try require(!row("rhr", metric: .restingHeartRate, value: -4).isValid(at: time), "reject negative RHR")
    try require(!row("series", metric: .heartbeatSeries).isValid(at: time), "series is not a quantity")
}

private func timestampQuality() throws {
    let end = time.addingTimeInterval(-10)
    try require(!row("future", end: time.addingTimeInterval(1)).isValid(at: time), "reject future")
    try require(!row("order", end: end, start: end.addingTimeInterval(1)).isValid(at: time), "reject reversed measurement")
    try require(!row("arrival", end: end, observed: end.addingTimeInterval(-1)).isValid(at: time), "reject observation before measurement")
    try require(!row("cutoff", end: end, observed: time.addingTimeInterval(1)).isValid(at: time), "enforce known time")
    let nonFiniteStart = Date(timeIntervalSince1970: -.infinity)
    try require(!row("infinite-start", end: end, start: nonFiniteStart).isValid(at: time), "reject nonfinite time")
}

private func eligibilityAndFootprint() throws {
    let targetEnd = time.addingTimeInterval(-180)
    let target = row("target", end: targetEnd)
    let oldest = calendar.date(byAdding: .day, value: -28, to: target.start)!
    let valid = [
        row("lower-bound", value: 10, end: oldest),
        row("second", value: 20, end: targetEnd.addingTimeInterval(-3 * 86_400)),
        row("third", value: 30, end: targetEnd.addingTimeInterval(-2 * 86_400)),
        row("fourth", value: 40, end: targetEnd.addingTimeInterval(-86_400)),
    ]
    let exclusions = [
        row("outside", value: 80, end: oldest.addingTimeInterval(-1)),
        row("overlap", value: 80, end: target.start),
        row("late", value: 80, end: targetEnd.addingTimeInterval(-300), observed: time.addingTimeInterval(1)),
        row("different-duration", value: 80, end: targetEnd.addingTimeInterval(-300),
            profile: Profile(source: profile.source, protocolID: profile.protocolID, context: .rest, durationGroup: "long")),
        row("different-protocol", value: 80, end: targetEnd.addingTimeInterval(-300),
            profile: Profile(source: profile.source, protocolID: "v2", context: .rest, durationGroup: profile.durationGroup)),
        target, valid[0],
    ]
    let result = assess(target, history: valid + exclusions)
    try require(result.baseline?.evidence == valid.map(\.id), "stable compatible evidence and half-open window")
    try require(result.baseline?.median == 25 && result.baseline?.lower == 17.5 && result.baseline?.upper == 32.5,
                "matches independent Phase 2 oracle")
    try require(result == assess(target, history: (valid + exclusions).reversed()), "input order does not change result")
}

private func comparisonBoundsAndDensity() throws {
    let historic = [10.0, 20, 30, 40].enumerated().map { item in
        row("history-\(item.offset)", value: item.element,
            end: time.addingTimeInterval(-Double(item.offset + 1) * 86_400))
    }
    for (value, expected) in [(17.4, Direction.below), (17.5, .within), (32.5, .within), (32.6, .above)] {
        try require(assess(row("target", value: value), history: historic).direction == expected, "inclusive quartiles")
    }
    let flat = historic.map { row($0.id, value: 25, end: $0.end) }
    let result = assess(row("target"), history: flat)
    try require(result.reason == .baselineFlat && result.direction == nil, "no interpretation when the reference band is flat")
    let yesterday = calendar.startOfDay(for: time).addingTimeInterval(-43_200)
    let dense = (0..<4).map { row("dense-\($0)", value: 10 + Double($0), end: yesterday.addingTimeInterval(Double($0))) }
    try require(assess(row("target"), history: dense).reason == .baselineInsufficient, "unique days required")
}

private func statusPrioritiesAndFreshness() throws {
    let target = row("target")
    try require(assess(target, availability: .sourceUnavailable, paused: true, storageFailed: true).status == .paused,
                "pause wins")
    try require(assess(target, availability: .sourceUnavailable, storageFailed: true).status == .sourceUnavailable,
                "source unavailable precedes storage failure")
    try require(assess(target, availability: .noVisibleSamples, storageFailed: true).reason == .storageUnavailable,
                "storage failure precedes empty")
    try require(assess(target, availability: .noVisibleSamples).value == nil, "no visible sample never represented as zero")
    try require(assess(row("unknown", profile: nil), policy: nil).status == .contextExcluded, "unclassified context before policy")
    try require(assess(target, policy: nil).status == .policyUnavailable, "no live comparison policy")

    let exact = target.end.addingTimeInterval(7_200)
    let atBoundary = assess(target, asOf: exact)
    let stale = assess(target, asOf: exact.addingTimeInterval(1))
    try require(atBoundary.status == .buildingBaseline && stale.status == .stale, "freshness expires after inclusive boundary")
    try require(stale.measuredAt == target.end && stale.calculatedAt > target.end, "measured and calculated are distinct")
}

private func localDayProjection() throws {
    var eastern = calendar
    eastern.timeZone = TimeZone(identifier: "America/New_York")!
    let query = eastern.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 12))!
    let start = eastern.startOfDay(for: query)
    let boundary = row("midnight", value: 0, end: start)
    let outside = row("future", end: query.addingTimeInterval(1))
    let wrongType = row("heart", metric: .heartRate, value: 65, end: start.addingTimeInterval(500))
    let days = Trends.days(in: [wrongType, outside, boundary], count: 7, asOf: query, calendar: eastern)
    try require(days.count == 7 && days.first?.date == eastern.date(byAdding: .day, value: -6, to: start), "seven dates across month")
    try require(days.dropLast().allSatisfy { $0.samples.isEmpty && !$0.isOpen }, "gaps and prior days are explicit")
    guard let today = days.last else { throw CheckFailure(description: "Missing today") }
    try require(today.end.timeIntervalSince(today.date) == 90_000 && today.isOpen, "DST fall-back day is 25 hours")
    try require(today.samples.map(\.id) == [boundary.id], "start boundary included, other metric and future excluded")
}

private func scoreCoding() throws {
    let result = assess(row("normal"))
    let encoded = try JSONEncoder().encode(result)
    let decoded = try JSONDecoder().decode(Assessment.self, from: encoded)
    let object = try JSONSerialization.jsonObject(with: encoded) as? [String: Any]
    try require(result == decoded && object?["score"] is NSNull, "explicit JSON null round trips")
    for forged in [0, 50, 100] {
        var changed = object ?? [:]
        changed["score"] = forged
        let data = try JSONSerialization.data(withJSONObject: changed)
        try require((try? JSONDecoder().decode(Assessment.self, from: data)) == nil, "reject numeric score")
    }
}

private func heartbeatContinuity() throws {
    var series = HeartbeatAccumulator(expected: 6, duration: 8)
    let offsets: [(Double, Bool)] = [(0, true), (1, false), (2.5, false), (5, true), (6, false), (8, false)]
    for (offset, gap) in offsets.dropLast() {
        let partial = try series.receive(offset: offset, gap: gap, done: false)
        try require(partial == nil, "only a completed series may publish evidence")
    }
    let result = try series.receive(offset: 8, gap: false, done: true)
    try require(result?.beats == 6 && result?.gapCount == 2, "final beat and leading gap are represented")
    try require(result?.longestSegment == 3, "a gap does not extend a continuous segment")
    do {
        _ = try series.receive(offset: 8, gap: false, done: true)
        throw CheckFailure(description: "a completed stream cannot publish a second result")
    } catch HeartbeatAccumulator.Issue.alreadyTerminated {}
}

private func heartbeatInvalidEvents() throws {
    for offset in [Double.nan, .infinity, -1, 0.5, 1, 4] {
        var series = HeartbeatAccumulator(expected: 2, duration: 3)
        _ = try series.receive(offset: 1, gap: false, done: false)
        do {
            _ = try series.receive(offset: offset, gap: true, done: true)
            throw CheckFailure(description: "invalid offset passed")
        } catch HeartbeatAccumulator.Issue.invalidOffset {}
        do {
            _ = try series.receive(offset: 2, gap: false, done: true)
            throw CheckFailure(description: "failed stream accepted more data")
        } catch HeartbeatAccumulator.Issue.alreadyTerminated {}
    }
    for (expected, done) in [(0, true), (3, true), (1, false)] {
        var series = HeartbeatAccumulator(expected: expected, duration: 3)
        do {
            _ = try series.receive(offset: 1, gap: false, done: done)
            throw CheckFailure(description: "a bad terminal event passed")
        } catch HeartbeatAccumulator.Issue.countMismatch {}
    }
}

private let cases: [(String, () throws -> Void)] = [
    ("Quantity structural quality", structuralQuality),
    ("Ordered finite timestamps and observation cutoff", timestampQuality),
    ("Baseline eligibility, history bounds and deterministic evidence", eligibilityAndFootprint),
    ("Inclusive bands, flat reference and distinct sample days", comparisonBoundsAndDensity),
    ("Status precedence, freshness boundary and time separation", statusPrioritiesAndFreshness),
    ("Local day boundaries, fall DST and chart gaps", localDayProjection),
    ("Closed score encoding and numeric injection rejection", scoreCoding),
    ("Heartbeat summary validates gaps and terminal callback", heartbeatContinuity),
    ("Heartbeat invalid offsets and count mismatch cannot publish", heartbeatInvalidEvents),
]

var failures = 0
for item in cases {
    do {
        try item.1()
        print("PASS \(item.0)")
    } catch {
        failures += 1
        print("FAIL \(item.0): \(error)")
    }
}
print("\(cases.count - failures)/\(cases.count) MVP unit checks passed")
if failures > 0 { exit(1) }
