import Darwin
import Foundation
import HealthKit

private enum SyntheticFixture {
    static let start = Date(timeIntervalSince1970: 1_700_000_000)
    static let observed = start.addingTimeInterval(180)
    static let window = start..<observed
    static let repeatedID = UUID(uuidString: "00000000-0000-4000-8000-000000000001")!

    static func sample(
        _ kind: QuantityKind, unit: HKUnit, value: Double, endsAfter seconds: TimeInterval,
        metadata: [String: Any]? = nil
    ) throws -> HKQuantitySample {
        HKQuantitySample(
            type: try AppleReadProbe.quantityType(kind),
            quantity: HKQuantity(unit: unit, doubleValue: value),
            start: start, end: start.addingTimeInterval(seconds), metadata: metadata
        )
    }

    static func observation(_ kind: QuantityKind = .sdnn) throws -> QuantityObservation {
        try QuantityObservation(
            id: repeatedID, kind: kind, value: 40, start: start,
            end: start.addingTimeInterval(30), observedAt: observed, source: "synthetic-watch"
        )
    }

    static func beat(_ offset: TimeInterval, gap: Bool = false, done: Bool = false) -> HeartbeatEvent {
        .beat(offset: offset, precededByGap: gap, done: done)
    }
}

@main
struct SyntheticChecks {
    static func main() {
        let suite = SyntheticChecks()
        let cases: [(String, () throws -> Void)] = [
            ("NativeReadPlanHasOnlyTheFourRequiredTypes", suite.testNativeReadPlanHasOnlyTheFourRequiredTypes),
            ("NativeQueryConstructionForEachTypeWithoutAHealthStore", suite.testNativeQueryConstructionForEachTypeWithoutAHealthStore),
            ("SDNNNormalizesSecondsToMillisecondsWithIndependentObservedAt", suite.testSDNNNormalizesSecondsToMillisecondsWithIndependentObservedAt),
            ("HRAndRHRNormalizeInBPMAndKeepDistinctMeasurementTimes", suite.testHRAndRHRNormalizeInBPMAndKeepDistinctMeasurementTimes),
            ("WindowIncludesLowerBoundaryAndExcludesUpperBoundary", suite.testWindowIncludesLowerBoundaryAndExcludesUpperBoundary),
            ("MotionMetadataAppliesOnlyToItsOwnHRAndMissingMetadataStaysUnknown", suite.testMotionMetadataAppliesOnlyToItsOwnHRAndMissingMetadataStaysUnknown),
            ("StructuralValidationRejectsNonfiniteNegativeZeroHRAndFutureTime", suite.testStructuralValidationRejectsNonfiniteNegativeZeroHRAndFutureTime),
            ("FullSnapshotEmptyAndIncrementalNoChangesAreDifferent", suite.testFullSnapshotEmptyAndIncrementalNoChangesAreDifferent),
            ("ReplayAndFailureArePerTypeAndTombstonesRequireAnExplicitID", suite.testReplayAndFailureArePerTypeAndTombstonesRequireAnExplicitID),
            ("SeriesIncludesTheFinalBeatAndComputesKnownSyntheticRMSSD", suite.testSeriesIncludesTheFinalBeatAndComputesKnownSyntheticRMSSD),
            ("SeriesGapSplitsSegmentsAndLeadingFlagDoesNotAddAnInterval", suite.testSeriesGapSplitsSegmentsAndLeadingFlagDoesNotAddAnInterval),
            ("SeriesWithOneIntervalHasNoSyntheticRMSSD", suite.testSeriesWithOneIntervalHasNoSyntheticRMSSD),
            ("SeriesRejectsEmptyIncompleteAndUnexpectedCount", suite.testSeriesRejectsEmptyIncompleteAndUnexpectedCount),
            ("SeriesRejectsInvalidOffsetsAndDiscardsPartialResultsOnErrorCancelOrTimeout", suite.testSeriesRejectsInvalidOffsetsAndDiscardsPartialResultsOnErrorCancelOrTimeout),
        ]
        var failures = 0
        for (name, verify) in cases {
            do {
                try verify()
                print("PASS \(name)")
            } catch {
                failures += 1
                print("FAIL \(name): \(error)")
            }
        }
        print("\(cases.count - failures)/\(cases.count) synthetic checks passed")
        if failures > 0 { exit(EXIT_FAILURE) }
    }
    func testNativeReadPlanHasOnlyTheFourRequiredTypes() throws {
        let types = try AppleReadProbe.readTypes()
        let expected = Set([
            HKQuantityTypeIdentifier.heartRateVariabilitySDNN.rawValue,
            HKQuantityTypeIdentifier.heartRate.rawValue,
            HKQuantityTypeIdentifier.restingHeartRate.rawValue,
            HKSeriesType.heartbeat().identifier,
        ])
        try equal(Set(types.map(\.identifier)), expected)
        try equal(types.count, 4)
        try check(AppleReadProbe.shareTypes.isEmpty)
    }

    func testNativeQueryConstructionForEachTypeWithoutAHealthStore() throws {
        for type in try AppleReadProbe.readTypes() {
            let sampleType = try require(type as? HKSampleType)
            let full = AppleReadProbe.fullSampleQuery(type: sampleType, window: SyntheticFixture.window, limit: 24) { _, _ in
                preconditionFailure("Offline spike must not execute a HealthKit query.")
            }
            try equal(full.objectType?.identifier, type.identifier)
            try equal(full.limit, 24)
            try check((full.predicate) != nil)

            let incremental = AppleReadProbe.incrementalSampleQuery(type: sampleType, anchor: nil, limit: 24) { _, _, _, _ in
                preconditionFailure("Offline spike must not execute a HealthKit query.")
            }
            try equal(incremental.objectType?.identifier, type.identifier)
        }
    }

    func testSDNNNormalizesSecondsToMillisecondsWithIndependentObservedAt() throws {
        let sample = try SyntheticFixture.sample(.sdnn, unit: .second(), value: 0.042, endsAfter: 75)
        let row = try require(AppleReadProbe.normalize(
            sample, as: .sdnn, observedAt: SyntheticFixture.observed, source: "synthetic-watch", in: SyntheticFixture.window
        ))
        try equal(row.value, 42, accuracy: 1e-9)
        try equal(row.start, SyntheticFixture.start)
        try equal(row.end, SyntheticFixture.start.addingTimeInterval(75))
        try equal(row.observedAt, SyntheticFixture.observed)
        try equal(row.id, sample.uuid)
        try equal(row.source, "synthetic-watch")
    }

    func testHRAndRHRNormalizeInBPMAndKeepDistinctMeasurementTimes() throws {
        let perSecond = HKUnit.count().unitDivided(by: .second())
        let hr = try SyntheticFixture.sample(.heartRate, unit: perSecond, value: 1.2, endsAfter: 100)
        let rhr = try SyntheticFixture.sample(.restingHeartRate, unit: QuantityKind.restingHeartRate.unit, value: 56, endsAfter: 40)
        let heart = try require(AppleReadProbe.normalize(
            hr, as: .heartRate, observedAt: SyntheticFixture.observed, source: nil, in: SyntheticFixture.window
        ))
        let resting = try require(AppleReadProbe.normalize(
            rhr, as: .restingHeartRate, observedAt: SyntheticFixture.observed, source: nil, in: SyntheticFixture.window
        ))
        try equal(heart.value, 72, accuracy: 1e-9)
        try equal(resting.value, 56, accuracy: 1e-9)
        try check(heart.end != resting.end)
        try check((heart.source) == nil)
        try rejects(try AppleReadProbe.normalize(
            hr, as: .restingHeartRate, observedAt: SyntheticFixture.observed, source: nil, in: SyntheticFixture.window
        ), .typeMismatch)
    }

    func testWindowIncludesLowerBoundaryAndExcludesUpperBoundary() throws {
        let lower = try SyntheticFixture.sample(.sdnn, unit: .second(), value: 0.042, endsAfter: 0)
        let upper = try SyntheticFixture.sample(.sdnn, unit: .second(), value: 0.042, endsAfter: 180)
        try check((try AppleReadProbe.normalize(
            lower, as: .sdnn, observedAt: SyntheticFixture.observed, source: nil, in: SyntheticFixture.window
        )) != nil)
        try check((try AppleReadProbe.normalize(
            upper, as: .sdnn, observedAt: SyntheticFixture.observed, source: nil, in: SyntheticFixture.window
        )) == nil)
    }

    func testMotionMetadataAppliesOnlyToItsOwnHRAndMissingMetadataStaysUnknown() throws {
        let metadata = [HKMetadataKeyHeartRateMotionContext: NSNumber(value: HKHeartRateMotionContext.active.rawValue)]
        let hr = try SyntheticFixture.sample(.heartRate, unit: QuantityKind.heartRate.unit, value: 70, endsAfter: 25, metadata: metadata)
        let unknown = try SyntheticFixture.sample(.heartRate, unit: QuantityKind.heartRate.unit, value: 60, endsAfter: 25)
        let sdnn = try SyntheticFixture.sample(.sdnn, unit: .second(), value: 0.04, endsAfter: 25)
        try equal(AppleReadProbe.heartRateMotionHint(for: hr), .active)
        try equal(AppleReadProbe.heartRateMotionHint(for: unknown), .unknown)
        try equal(AppleReadProbe.heartRateMotionHint(for: sdnn), .unknown)
    }

    func testStructuralValidationRejectsNonfiniteNegativeZeroHRAndFutureTime() throws {
        func make(_ kind: QuantityKind, _ value: Double, until end: Date = SyntheticFixture.start) throws -> QuantityObservation {
            try QuantityObservation(id: SyntheticFixture.repeatedID, kind: kind, value: value,
                                    start: SyntheticFixture.start, end: end, observedAt: SyntheticFixture.observed, source: nil)
        }
        for value in [Double.nan, .infinity, -1] {
            try rejects(try make(.sdnn, value), .invalidQuantity)
        }
        for kind in [QuantityKind.heartRate, .restingHeartRate] {
            try rejects(try make(kind, 0), .invalidQuantity)
        }
        try equal(try make(.sdnn, 0).value, 0)
        try rejects(try make(.sdnn, 42, until: SyntheticFixture.observed.addingTimeInterval(1)), .invalidTime)
        try rejects(try make(.sdnn, 42, until: SyntheticFixture.start.addingTimeInterval(-1)), .invalidTime)
    }

    func testFullSnapshotEmptyAndIncrementalNoChangesAreDifferent() throws {
        var ledger = QuantityLedger(kind: .sdnn)
        let row = try SyntheticFixture.observation()
        try equal(ledger.apply(.success([row]), scope: .incremental, nextCursor: "A"), .changesApplied)
        try equal(ledger.apply(.success([]), scope: .fullSnapshot), .noVisibleSamples)
        try equal(ledger.apply(.success([]), scope: .incremental, nextCursor: "A"), .noChanges)
        try equal(ledger.observations, [row.id: row])
        try equal(ledger.cursor, "A")
    }

    func testReplayAndFailureArePerTypeAndTombstonesRequireAnExplicitID() throws {
        var sdnn = QuantityLedger(kind: .sdnn)
        var hr = QuantityLedger(kind: .heartRate)
        let row = try SyntheticFixture.observation()
        let heart = try SyntheticFixture.observation(.heartRate)
        for _ in 0..<2 {
            try equal(sdnn.apply(.success([row]), scope: .incremental, nextCursor: "A"), .changesApplied)
        }
        try equal(hr.apply(.success([heart]), scope: .incremental, nextCursor: "HR"), .changesApplied)
        try equal(sdnn.apply(.failure(.queryFailed), scope: .incremental, removed: [row.id], nextCursor: "B"), .failed(.queryFailed))
        try equal(sdnn.apply(.success([heart]), scope: .incremental, nextCursor: "B"), .failed(.typeMismatch))
        try equal(sdnn.observations.count, 1)
        try equal(sdnn.cursor, "A")
        try equal(sdnn.apply(.success([]), scope: .incremental, removed: [row.id], nextCursor: "C"), .changesApplied)
        try check(sdnn.observations.isEmpty)
        try equal(sdnn.cursor, "C")
        try equal(hr.observations, [heart.id: heart])
        try equal(hr.cursor, "HR")
    }

    func testSeriesIncludesTheFinalBeatAndComputesKnownSyntheticRMSSD() throws {
        let events = [
            SyntheticFixture.beat(0), SyntheticFixture.beat(0.8), SyntheticFixture.beat(1.7),
            SyntheticFixture.beat(2.5, done: true),
        ]
        let result = try HeartbeatProbe.collect(events, expectedBeatCount: 4, duration: 2.5)
        let segment = try require(result.segments.first)
        try equal(result.beatCount, 4)
        try equal(segment.adjacentPairCount, 2)
        try equal(try require(segment.syntheticRMSSDMS), 100, accuracy: 1e-9)
        try equal(try require(result.longestSegmentSeconds), 2.5, accuracy: 1e-9)
    }

    func testSeriesGapSplitsSegmentsAndLeadingFlagDoesNotAddAnInterval() throws {
        let events = [
            SyntheticFixture.beat(0, gap: true), SyntheticFixture.beat(0.75), SyntheticFixture.beat(1.75),
            SyntheticFixture.beat(5, gap: true), SyntheticFixture.beat(6), SyntheticFixture.beat(7, done: true),
        ]
        let result = try HeartbeatProbe.collect(events, expectedBeatCount: 6, duration: 7)
        try equal(result.flaggedGapCount, 2)
        try equal(result.segments.map(\.intervalsMS), [[750, 1_000], [1_000, 1_000]])
        try equal(result.segments.compactMap(\.syntheticRMSSDMS), [250, 0])
        try equal(result.longestSegmentSeconds, 2)
    }

    func testSeriesWithOneIntervalHasNoSyntheticRMSSD() throws {
        let events = [SyntheticFixture.beat(0), SyntheticFixture.beat(1, done: true)]
        let result = try HeartbeatProbe.collect(events, expectedBeatCount: 2, duration: 1)
        try equal(result.segments.first?.intervalsMS, [1_000])
        try check((result.segments.first?.syntheticRMSSDMS) == nil)
    }

    func testSeriesRejectsEmptyIncompleteAndUnexpectedCount() throws {
        let partial = [SyntheticFixture.beat(0), SyntheticFixture.beat(1)]
        let final = [SyntheticFixture.beat(0), SyntheticFixture.beat(1, done: true)]
        for example in [[], partial, final] {
            try rejects(try HeartbeatProbe.collect(example, expectedBeatCount: 3, duration: 2), .incompleteSeries)
        }
    }

    func testSeriesRejectsInvalidOffsetsAndDiscardsPartialResultsOnErrorCancelOrTimeout() throws {
        for offset in [Double.nan, -1, 0.25, 0.5, 3] {
            let invalid = [SyntheticFixture.beat(0.5), SyntheticFixture.beat(offset, done: true)]
            try rejects(try HeartbeatProbe.collect(invalid, expectedBeatCount: 2, duration: 2), .invalidBeat)
        }
        for issue in [ProbeIssue.queryFailed, .cancelled, .timedOut] {
            let interrupted = [SyntheticFixture.beat(0), .failed(issue), SyntheticFixture.beat(1, done: true)]
            try rejects(try HeartbeatProbe.collect(interrupted, expectedBeatCount: 2, duration: 2), issue)
        }
    }
}

private struct CheckFailure: Error, CustomStringConvertible {
    let description: String
}

private func check(_ condition: @autoclosure () throws -> Bool, line: UInt = #line) throws {
    guard try condition() else { throw CheckFailure(description: "Assertion failed at line \(line)") }
}

private func equal<Value: Equatable>(
    _ actual: @autoclosure () throws -> Value, _ expected: Value, line: UInt = #line
) throws {
    let value = try actual()
    guard value == expected else {
        throw CheckFailure(description: "Line \(line): expected \(expected), got \(value)")
    }
}

private func equal(
    _ actual: @autoclosure () throws -> Double, _ expected: Double,
    accuracy: Double, line: UInt = #line
) throws {
    let value = try actual()
    guard abs(value - expected) <= accuracy else {
        throw CheckFailure(description: "Line \(line): expected \(expected) ± \(accuracy), got \(value)")
    }
}

private func require<Value>(_ value: Value?, line: UInt = #line) throws -> Value {
    guard let value else { throw CheckFailure(description: "Missing value at line \(line)") }
    return value
}

private func rejects(
    _ operation: @autoclosure () throws -> Any?, _ expected: ProbeIssue, line: UInt = #line
) throws {
    do {
        _ = try operation()
    } catch {
        guard error as? ProbeIssue == expected else {
            throw CheckFailure(description: "Line \(line): expected \(expected), got \(error)")
        }
        return
    }
    throw CheckFailure(description: "Line \(line): expected \(expected), got success")
}
