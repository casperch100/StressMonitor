import Foundation

private let daySeconds = 86_400
private let maxTimestamp = 253_402_300_799
private let version = "phase2-poc-v1"

struct FixtureError: Error, CustomStringConvertible {
    let description: String

    init(_ description: String) {
        self.description = description
    }
}

enum Model: String, Codable {
    case sdnn = "M01"
    case rmssd = "M02"
    case baevsky = "M03"
}

struct FixtureSuite: Decodable {
    let schemaVersion: Int
    let synthetic: Bool
    let fixtureVersion: String
    let policies: [String: FixturePolicy]
    let profiles: [String: Profile]
    let samples: [String: Sample]
    let histories: [String: [String]]
    let cases: [FixtureCase]
}

struct FixturePolicy: Decodable {
    let lookbackDays: Int
    let minSamples: Int
    let minDays: Int
    let freshnessSeconds: Int
    let lowerQuantile: Double
    let upperQuantile: Double
    let rmssdMinPairs: Int
    let siBinWidthMs: Int
    let siBinOriginMs: Int
    let siMinIntervals: Int

    func validate() throws {
        guard lookbackDays > 0, lookbackDays <= maxTimestamp / daySeconds,
              minSamples > 0, minDays > 0, freshnessSeconds > 0, rmssdMinPairs > 0,
              siBinWidthMs > 0, siMinIntervals > 0,
              siBinOriginMs >= 0, siBinOriginMs < siBinWidthMs,
              lowerQuantile >= 0, lowerQuantile < 0.5, upperQuantile > 0.5, upperQuantile <= 1 else {
            throw FixtureError("Invalid fixture policy")
        }
    }
}

struct Profile: Decodable, Equatable {
    let person: String?
    let source: String?
    let context: String
    let protocolID: String?
    let durationGroup: String?

    private enum CodingKeys: String, CodingKey {
        case person, source, context, durationGroup
        case protocolID = "protocol"
    }

    var hasProvenance: Bool {
        [person, source, protocolID, durationGroup].allSatisfy { $0?.isEmpty == false }
    }
}

struct Sample: Decodable {
    let profile: String
    let startAt: Int
    let endAt: Int
    let observedAt: Int
    let sdnnMs: Double?
    let nnSegmentsMs: [[Int]]?
    let seriesComplete: Bool?

    var hasValidDates: Bool {
        startAt >= 0 && startAt <= endAt && endAt <= observedAt && observedAt <= maxTimestamp
    }
}

struct FixtureCase: Decodable {
    let id: String
    let model: Model
    let target: String?
    let history: String
    let policy: String?
    let asOf: Int
    let knownBy: Int
}

struct Baseline: Encodable {
    let lowerMs: Double
    let medianMs: Double
    let upperMs: Double
}

// Fixture reports serialize absent results, including the permanently closed score, as JSON null.
@propertyWrapper
struct Nullable<Value: Encodable>: Encodable {
    var wrappedValue: Value?

    func encode(to encoder: Encoder) throws {
        var output = encoder.singleValueContainer()
        if let wrappedValue {
            try output.encode(wrappedValue)
        } else {
            try output.encodeNil()
        }
    }
}

struct Evaluation: Encodable {
    let id: String
    let model: Model
    let synthetic = true
    let specVersion = version
    let fixtureVersion: String
    @Nullable var policyId: String?
    let calculatedAt: Int
    let knownBy: Int
    @Nullable var measuredAt: Int? = nil
    @Nullable var observedAt: Int? = nil
    @Nullable var observationMs: Double? = nil
    @Nullable var intervalCount: Int? = nil
    @Nullable var pairCount: Int? = nil
    var historyIds: [String] = []
    var historyDayCount = 0
    @Nullable var baseline: Baseline? = nil
    @Nullable var comparison: String? = nil
    @Nullable var rawSI: Double? = nil
    @Nullable var modalCenterMs: Double? = nil
    private let _score = Nullable<Int>(wrappedValue: nil)
    fileprivate(set) var status = ""
    fileprivate(set) var reason = ""

    private enum CodingKeys: String, CodingKey {
        case id, model, synthetic, specVersion, fixtureVersion, policyId, calculatedAt, knownBy, measuredAt, observedAt
        case observationMs, intervalCount, pairCount, historyIds, historyDayCount, baseline, comparison
        case rawSI, modalCenterMs, status, reason
        case _score = "score"
    }

    init(for testCase: FixtureCase, fixtureVersion: String) {
        id = testCase.id
        model = testCase.model
        self.fixtureVersion = fixtureVersion
        policyId = testCase.policy
        calculatedAt = testCase.asOf
        knownBy = testCase.knownBy
    }

    mutating func conclude(_ status: String, _ reason: String) -> Evaluation {
        self.status = status
        self.reason = reason
        return self
    }
}

private enum ObservationIssue: String, Error {
    case missingSDNN, invalidSDNN, missingIntervals, incompleteSeries, invalidIntervals
    case tooFewAdjacentPairs, researchIndexRequiresContinuousSegment, tooFewIntervals
    case zeroIntervalRange, nonpositiveModalCenter
}

private func required<Value>(_ value: Value?, _ label: String) throws -> Value {
    guard let value else { throw FixtureError("Unknown fixture reference: \(label)") }
    return value
}

private func sdnn(_ sample: Sample) throws -> Double {
    guard let value = sample.sdnnMs else { throw ObservationIssue.missingSDNN }
    guard value.isFinite, value >= 0 else { throw ObservationIssue.invalidSDNN }
    return value
}

private func intervals(_ sample: Sample) throws -> [[Int]] {
    guard let segments = sample.nnSegmentsMs, !segments.isEmpty else { throw ObservationIssue.missingIntervals }
    guard sample.seriesComplete == true else { throw ObservationIssue.incompleteSeries }
    guard segments.allSatisfy({ !$0.isEmpty && $0.allSatisfy { $0 > 0 } }) else {
        throw ObservationIssue.invalidIntervals
    }
    return segments
}

private func pairCount(_ segments: [[Int]]) -> Int {
    segments.reduce(0) { $0 + $1.count - 1 }
}

private func rmssd(_ segments: [[Int]], pairs: Int) -> Double {
    var sumOfSquares = 0.0
    for segment in segments {
        for (current, next) in zip(segment, segment.dropFirst()) {
            let delta = Double(next - current)
            sumOfSquares += delta * delta
        }
    }
    return (sumOfSquares / Double(pairs)).squareRoot()
}

private func rawBaevsky(_ segments: [[Int]], policy: FixturePolicy) throws -> (index: Double, modalCenterMs: Double) {
    guard segments.count == 1, let nn = segments.first else {
        throw ObservationIssue.researchIndexRequiresContinuousSegment
    }
    guard nn.count >= max(2, policy.siMinIntervals), let low = nn.min(), let high = nn.max() else {
        throw ObservationIssue.tooFewIntervals
    }
    guard high > low else { throw ObservationIssue.zeroIntervalRange }

    // Int division truncates toward zero. The adjustment matches mathematical floor.
    let width = policy.siBinWidthMs
    let origin = policy.siBinOriginMs
    var histogram: [Int: Int] = [:]
    for interval in nn {
        let offset = interval - origin
        let bin = offset / width - (offset % width < 0 ? 1 : 0)
        histogram[bin, default: 0] += 1
    }
    guard let mode = histogram.max(by: { left, right in
        left.value == right.value ? left.key > right.key : left.value < right.value
    }) else {
        throw ObservationIssue.tooFewIntervals
    }
    let center = Double(origin) + (Double(mode.key) + 0.5) * Double(width)
    guard center > 0 else { throw ObservationIssue.nonpositiveModalCenter }
    let percent = 100 * Double(mode.value) / Double(nn.count)
    return (percent / (2 * (center / 1_000) * (Double(high - low) / 1_000)), center)
}

private func quantile(_ sorted: [Double], at percentile: Double) -> Double {
    let position = percentile * Double(sorted.count - 1)
    let index = Int(position.rounded(.down))
    let low = sorted[index]
    let high = sorted[min(index + 1, sorted.count - 1)]
    return low + (position - Double(index)) * (high - low)
}

private struct HistoricalReading {
    let id: String
    let endAt: Int
    let value: Double
}

private func eligibleHistory(
    in suite: FixtureSuite, for testCase: FixtureCase, target: Sample,
    profile: Profile, policy: FixturePolicy
) throws -> [HistoricalReading] {
    let oldestEnd = target.startAt - policy.lookbackDays * daySeconds
    let references = try required(suite.histories[testCase.history], testCase.history)
    var history: [HistoricalReading] = []
    for id in Set(references) where id != testCase.target {
        let sample = try required(suite.samples[id], id)
        let source = try required(suite.profiles[sample.profile], sample.profile)
        guard source == profile, sample.hasValidDates,
              oldestEnd <= sample.endAt, sample.endAt < target.startAt,
              sample.observedAt <= testCase.knownBy else { continue }

        do {
            let value: Double
            if testCase.model == .sdnn {
                value = try sdnn(sample)
            } else {
                let segments = try intervals(sample)
                let pairs = pairCount(segments)
                guard pairs >= policy.rmssdMinPairs else { continue }
                value = rmssd(segments, pairs: pairs)
            }
            history.append(HistoricalReading(id: id, endAt: sample.endAt, value: value))
        } catch is ObservationIssue {
            continue
        }
    }
    return history.sorted { ($0.endAt, $0.id) < ($1.endAt, $1.id) }
}

// RQ-006–010, RQ-015, RQ-017. Policy parameters are read only from synthetic fixtures.
private func evaluate(_ testCase: FixtureCase, in suite: FixtureSuite) throws -> Evaluation {
    guard testCase.knownBy >= 0, testCase.knownBy <= testCase.asOf, testCase.asOf <= maxTimestamp else {
        throw FixtureError("Fixture clock and snapshot cutoff are inconsistent")
    }
    let requestedPolicy = try testCase.policy.map { try required(suite.policies[$0], $0) }
    var result = Evaluation(for: testCase, fixtureVersion: suite.fixtureVersion)
    guard let id = testCase.target else { return result.conclude("noVisibleSamples", "noTarget") }
    let target = try required(suite.samples[id], id)
    guard target.hasValidDates else { return result.conclude("invalidData", "invalidTime") }
    guard target.observedAt <= testCase.knownBy else { return result.conclude("noVisibleSamples", "targetNotVisible") }
    result.measuredAt = target.endAt
    result.observedAt = target.observedAt

    var segments: [[Int]] = []
    do {
        if testCase.model == .sdnn {
            result.observationMs = try sdnn(target)
        } else {
            segments = try intervals(target)
            result.intervalCount = segments.reduce(0) { $0 + $1.count }
            if testCase.model == .rmssd {
                let pairs = pairCount(segments)
                result.pairCount = pairs
                guard pairs >= (requestedPolicy?.rmssdMinPairs ?? 1) else {
                    throw ObservationIssue.tooFewAdjacentPairs
                }
                result.observationMs = rmssd(segments, pairs: pairs)
            }
        }
    } catch let issue as ObservationIssue {
        return result.conclude("invalidData", issue.rawValue)
    }

    let profile = try required(suite.profiles[target.profile], target.profile)
    guard profile.context == "rest" else { return result.conclude("contextExcluded", "nonRestContext") }
    guard profile.hasProvenance else { return result.conclude("contextExcluded", "missingProvenance") }
    guard let policy = requestedPolicy else { return result.conclude("policyUnavailable", "missingFixturePolicy") }
    guard testCase.asOf - target.endAt <= policy.freshnessSeconds else {
        return result.conclude("stale", "fixtureFreshnessExceeded")
    }

    if testCase.model == .baevsky {
        do {
            let raw = try rawBaevsky(segments, policy: policy)
            result.rawSI = raw.index
            result.modalCenterMs = raw.modalCenterMs
        } catch let issue as ObservationIssue {
            return result.conclude("invalidData", issue.rawValue)
        }
        return result.conclude("researchIndexOnly", "rawBaevskyIndex")
    }

    let history = try eligibleHistory(in: suite, for: testCase, target: target, profile: profile, policy: policy)
    result.historyIds = history.map(\.id)
    result.historyDayCount = Set(history.map { $0.endAt / daySeconds }).count
    guard history.count >= policy.minSamples, result.historyDayCount >= policy.minDays else {
        return result.conclude("buildingBaseline", "insufficientHistory")
    }

    let sorted = history.map(\.value).sorted()
    let lower = quantile(sorted, at: policy.lowerQuantile)
    let upper = quantile(sorted, at: policy.upperQuantile)
    result.baseline = Baseline(lowerMs: lower, medianMs: quantile(sorted, at: 0.5), upperMs: upper)
    guard lower < upper else { return result.conclude("buildingBaseline", "flatReference") }

    let measured = try required(result.observationMs, "computed HRV observation")
    let comparison = measured < lower ? "below" : measured > upper ? "above" : "within"
    result.comparison = comparison
    return result.conclude("comparisonOnly", "\(comparison)Reference")
}

func evaluate(_ suite: FixtureSuite) throws -> [Evaluation] {
    guard suite.synthetic, suite.schemaVersion == 1 else {
        throw FixtureError("Expected an explicitly synthetic schema version 1 fixture")
    }
    for policy in suite.policies.values {
        try policy.validate()
    }
    return try suite.cases.map { try evaluate($0, in: suite) }
}
