#if os(iOS) || os(macOS)
import Foundation
@preconcurrency import HealthKit
import StressApplication
import StressDomain

// RQ-001–005. This adapter uses only HealthKit read operations.
public final class HealthKitProvider: HealthDataProvider, @unchecked Sendable {
    private let store = HKHealthStore()
    public var provenance: DataProvenance { .health }

    public init() {}

    public func authorize() async -> Access {
        guard HKHealthStore.isHealthDataAvailable() else { return .unsupported }
        do {
            var types = try Set<HKObjectType>(Metric.allCases.map { try sampleType($0) })
            if let steps = HKObjectType.quantityType(forIdentifier: .stepCount) { types.insert(steps) }
            // BR-26 (ADR-013). Sleep records, read only.
            if let sleep = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) { types.insert(sleep) }
            try await store.requestAuthorization(toShare: [], read: types)
            return Task.isCancelled ? .cancelled : .completed
        } catch let error as HKError where error.code == .errorUserCanceled {
            return .cancelled
        } catch {
            return Task.isCancelled ? .cancelled : .failed
        }
    }

    public func read(since: Date, asOf: Date, cursors: [Metric: Cursor]) async -> [Metric: Batch] {
        guard HKHealthStore.isHealthDataAvailable() else {
            return Dictionary(uniqueKeysWithValues: Metric.allCases.map { ($0, Batch(.sourceUnavailable)) })
        }
        return await withTaskGroup(of: (Metric, Batch).self) { group in
            for metric in Metric.allCases {
                group.addTask {
                    do {
                        return (metric, try await self.read(metric, since: since, asOf: asOf, cursor: cursors[metric]))
                    } catch {
                        return (metric, Batch(.unavailable))
                    }
                }
            }
            var output: [Metric: Batch] = [:]
            for await (metric, batch) in group { output[metric] = batch }
            return output
        }
    }

    /// BR-20, DC-11. A cumulative sum of today's steps. No statistic, no authorization or any failure is none, never 0.
    public func dailySteps(dayStart: Date, asOf: Date) async -> StepsReading {
        guard HKHealthStore.isHealthDataAvailable(),
              let type = HKObjectType.quantityType(forIdentifier: .stepCount) else { return .none }
        let window = HKQuery.predicateForSamples(withStart: dayStart, end: asOf, options: .strictStartDate)
        do {
            let sum: Double? = try await run { finish in
                HKStatisticsQuery(quantityType: type, quantitySamplePredicate: window, options: .cumulativeSum) {
                    _, statistics, error in
                    if let error { finish(.failure(error)) }
                    else { finish(.success(statistics?.sumQuantity()?.doubleValue(for: .count()))) }
                }
            }
            guard let sum, sum.isFinite, sum >= 0 else { return .none }
            return .count(Int(sum.rounded()), asOf: asOf)
        } catch {
            return .none
        }
    }

    /// BR-26, DC-13. Last night's Apple Watch sleep records, summed by `SleepNight`. Any failure or no records is none.
    public func lastNightSleep(asOf: Date, calendar: Calendar) async -> SleepReading {
        guard HKHealthStore.isHealthDataAvailable(),
              let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis),
              let window = SleepNight.window(asOf: asOf, calendar: calendar) else { return .none }
        // Records that overlap the window; SleepNight clips them to it.
        let predicate = HKQuery.predicateForSamples(withStart: window.start, end: window.end, options: [])
        do {
            let segments: [SleepSegment] = try await run { finish in
                HKSampleQuery(sampleType: type, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil) {
                    _, samples, error in
                    if let error { finish(.failure(error)); return }
                    let mapped = (samples as? [HKCategorySample] ?? []).compactMap { sample -> SleepSegment? in
                        guard let value = HKCategoryValueSleepAnalysis(rawValue: sample.value) else { return nil }
                        let stage: SleepStage
                        switch value {
                        case .inBed: stage = .inBed
                        case .awake: stage = .awake
                        default: stage = .asleep // core, deep, REM, unspecified
                        }
                        let fromWatch = sample.sourceRevision.productType?.hasPrefix("Watch") ?? false
                        return SleepSegment(start: sample.startDate, end: sample.endDate, stage: stage, fromWatch: fromWatch)
                    }
                    finish(.success(mapped))
                }
            }
            return SleepNight.lastNight(segments, asOf: asOf, calendar: calendar).map(SleepReading.night) ?? .none
        } catch {
            return .none
        }
    }

    /// BR-27, DC-14. Today's heart-rate samples for the 0–24 h chart; read live, never stored. Failure is empty.
    public func todayHeartRate(dayStart: Date, asOf: Date) async -> [TimedValue] {
        guard HKHealthStore.isHealthDataAvailable(),
              let type = HKObjectType.quantityType(forIdentifier: .heartRate) else { return [] }
        let window = HKQuery.predicateForSamples(withStart: dayStart, end: asOf, options: .strictStartDate)
        let unit = HKUnit.count().unitDivided(by: .minute())
        do {
            return try await run { finish in
                HKSampleQuery(sampleType: type, predicate: window, limit: HKObjectQueryNoLimit,
                              sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: true)]) {
                    _, samples, error in
                    if let error { finish(.failure(error)); return }
                    finish(.success((samples as? [HKQuantitySample] ?? []).map {
                        TimedValue(time: $0.endDate, value: $0.quantity.doubleValue(for: unit))
                    }))
                }
            }
        } catch {
            return []
        }
    }

    private enum QueryError: Error { case unsupportedType, incompletePage, timeout }

    private func sampleType(_ metric: Metric) throws -> HKSampleType {
        let identifier: HKQuantityTypeIdentifier
        switch metric {
        case .sdnn: identifier = .heartRateVariabilitySDNN
        case .heartRate: identifier = .heartRate
        case .restingHeartRate: identifier = .restingHeartRate
        case .respiratoryRate: identifier = .respiratoryRate
        case .oxygenSaturation: identifier = .oxygenSaturation
        case .heartbeatSeries: return HKSeriesType.heartbeat()
        }
        guard let type = HKObjectType.quantityType(forIdentifier: identifier) else { throw QueryError.unsupportedType }
        return type
    }

    private func read(_ metric: Metric, since: Date, asOf: Date, cursor: Cursor?) async throws -> Batch {
        let type = try sampleType(metric)
        let window = HKQuery.predicateForSamples(withStart: since, end: asOf, options: .strictEndDate)
        let latest: HKSample? = try await run { finish in
            HKSampleQuery(sampleType: type, predicate: window, limit: 1,
                          sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]) {
                _, samples, error in
                if let error { finish(.failure(error)) } else { finish(.success(samples?.first)) }
            }
        }
        let latestObservedAt = Date()
        if metric == .heartbeatSeries {
            guard let latest else { return Batch(.noVisibleSamples) }
            guard let series = latest as? HKHeartbeatSeriesSample else { throw QueryError.unsupportedType }
            let evidence = try await heartbeatEvidence(series)
            return Batch(.observed, series: SeriesEvidence(
                beats: evidence.beats, gapCount: evidence.gapCount, longestSegment: evidence.longestSegment,
                sampleID: series.uuid.uuidString, measuredAt: series.endDate, observedAt: latestObservedAt
            ))
        }

        if let latest, !(latest is HKQuantitySample) { throw QueryError.unsupportedType }
        let latestQuantity = (latest as? HKQuantitySample).map { normalize($0, metric: metric, observedAt: latestObservedAt) }
        guard metric == .sdnn else {
            guard let latestQuantity else { return Batch(.noVisibleSamples) }
            return Batch(.observed, samples: [latestQuantity], latestID: latestQuantity.id)
        }

        // The predicate for an anchor is fixed to its original lower bound.
        let lowerBound = cursor?.lowerBound ?? since
        let predicate = HKQuery.predicateForSamples(withStart: lowerBound, end: nil, options: .strictEndDate)
        var anchor: HKQueryAnchor?
        if let cursor {
            anchor = try NSKeyedUnarchiver.unarchivedObject(ofClass: HKQueryAnchor.self, from: cursor.data)
            guard anchor != nil else { throw QueryError.incompletePage }
        }
        var samples: [Sample] = []
        var removed: Set<String> = []
        let limit = 500
        for _ in 0..<40 {
            try Task.checkCancellation()
            let inputAnchor = anchor
            let page: Page = try await run { finish in
                HKAnchoredObjectQuery(type: type, predicate: predicate, anchor: inputAnchor, limit: limit) {
                    _, additions, deletions, next, error in
                    if let error {
                        finish(.failure(error))
                    } else if let next {
                        finish(.success(Page(samples: additions ?? [], deletions: deletions ?? [], anchor: next)))
                    } else {
                        finish(.failure(QueryError.incompletePage))
                    }
                }
            }
            let pageObservedAt = Date()
            for sample in page.samples {
                guard let quantity = sample as? HKQuantitySample else { throw QueryError.unsupportedType }
                samples.append(normalize(quantity, metric: metric, observedAt: pageObservedAt))
            }
            for deletion in page.deletions { removed.insert(deletion.uuid.uuidString) }
            anchor = page.anchor
            if page.samples.count + page.deletions.count < limit {
                let changed = !samples.isEmpty || !removed.isEmpty || cursor == nil
                let availability: Availability = latestQuantity == nil ? .noVisibleSamples : (changed ? .observed : .noChanges)
                if let latestQuantity { samples.insert(latestQuantity, at: 0) }
                return Batch(availability, samples: samples, removed: removed,
                             cursor: Cursor(data: try NSKeyedArchiver.archivedData(
                                withRootObject: page.anchor, requiringSecureCoding: true
                             ), lowerBound: lowerBound), latestID: latestQuantity?.id)
            }
        }
        throw QueryError.incompletePage
    }

    private struct Page: @unchecked Sendable {
        let samples: [HKSample]
        let deletions: [HKDeletedObject]
        let anchor: HKQueryAnchor
    }

    private func normalize(_ sample: HKQuantitySample, metric: Metric, observedAt: Date) -> Sample {
        // BR-21. HealthKit stores oxygen saturation as a 0–1 fraction; the app shows a percentage.
        let unit: HKUnit = switch metric {
        case .sdnn: .secondUnit(with: .milli)
        case .oxygenSaturation: .percent()
        default: .count().unitDivided(by: .minute())
        }
        var context: Context = .unknown
        if metric == .heartRate,
           (sample.metadata?[HKMetadataKeyHeartRateMotionContext] as? NSNumber)?.intValue == HKHeartRateMotionContext.active.rawValue {
            context = .active
        }
        let revision = sample.sourceRevision
        let profile = Profile(
            source: revision.source.bundleIdentifier,
            protocolID: [revision.productType, revision.version].compactMap { $0 }.joined(separator: "/"),
            context: context, durationGroup: "unclassified"
        )
        return Sample(id: sample.uuid.uuidString, metric: metric,
                      value: sample.quantity.is(compatibleWith: unit)
                          ? sample.quantity.doubleValue(for: unit) * (metric == .oxygenSaturation ? 100 : 1) : nil,
                      unit: metric.unit, start: sample.startDate, end: sample.endDate, observedAt: observedAt, profile: profile)
    }

    private func heartbeatEvidence(_ series: HKHeartbeatSeriesSample) async throws -> SeriesEvidence {
        let collector = SeriesCollector(expected: series.count, duration: series.endDate.timeIntervalSince(series.startDate))
        return try await run { finish in
            HKHeartbeatSeriesQuery(heartbeatSeries: series) { _, offset, gap, done, error in
                if let error { finish(.failure(error)) }
                else if let result = collector.receive(offset: offset, gap: gap, done: done) { finish(result) }
            }
        }
    }

    private func run<Value: Sendable>(
        _ makeQuery: (@escaping @Sendable (Result<Value, Error>) -> Void) -> HKQuery
    ) async throws -> Value {
        try await withCheckedThrowingContinuation { continuation in
            let response = QueryResponse(continuation)
            let query = makeQuery { _ = response.finish($0) }
            store.execute(query)
            DispatchQueue.global().asyncAfter(deadline: .now() + 12) { [store] in
                if response.finish(.failure(QueryError.timeout)) { store.stop(query) }
            }
        }
    }

    private final class QueryResponse<Value: Sendable>: @unchecked Sendable {
        private let lock = NSLock()
        private var continuation: CheckedContinuation<Value, Error>?
        init(_ continuation: CheckedContinuation<Value, Error>) { self.continuation = continuation }

        func finish(_ result: Result<Value, Error>) -> Bool {
            let waiting = lock.withLock {
                let current = continuation
                continuation = nil
                return current
            }
            waiting?.resume(with: result)
            return waiting != nil
        }
    }

    private final class SeriesCollector: @unchecked Sendable {
        private let lock = NSLock()
        private var accumulator: HeartbeatAccumulator

        init(expected: Int, duration: TimeInterval) {
            accumulator = HeartbeatAccumulator(expected: expected, duration: duration)
        }

        func receive(offset: TimeInterval, gap: Bool, done: Bool) -> Result<SeriesEvidence, Error>? {
            lock.withLock {
                do {
                    return try accumulator.receive(offset: offset, gap: gap, done: done).map { .success($0) }
                } catch {
                    return .failure(error)
                }
            }
        }
    }
}
#endif
