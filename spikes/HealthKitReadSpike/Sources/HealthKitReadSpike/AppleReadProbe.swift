import Foundation
import HealthKit

enum QuantityKind: CaseIterable, Sendable {
    case sdnn
    case heartRate
    case restingHeartRate

    var identifier: HKQuantityTypeIdentifier {
        switch self {
        case .sdnn: .heartRateVariabilitySDNN
        case .heartRate: .heartRate
        case .restingHeartRate: .restingHeartRate
        }
    }

    var unit: HKUnit {
        switch self {
        case .sdnn: .secondUnit(with: .milli)
        case .heartRate, .restingHeartRate: .count().unitDivided(by: .minute())
        }
    }
}

enum AuthorizationOutcome: Equatable {
    case completed
    case cancelled
    case unsupported
    case failed
}

enum AppleReadProbe {
    // RQ-001–005. The native factories construct queries without executing them.
    static func readTypes() throws -> Set<HKObjectType> {
        var types = Set<HKObjectType>([HKSeriesType.heartbeat()])
        for kind in QuantityKind.allCases {
            types.insert(try quantityType(kind))
        }
        return types
    }

    static func quantityType(_ kind: QuantityKind) throws -> HKQuantityType {
        guard let type = HKObjectType.quantityType(forIdentifier: kind.identifier) else {
            throw ProbeIssue.unavailableType
        }
        return type
    }

    static var shareTypes: Set<HKSampleType> { [] }

    // This entry point is for a signed iPhone harness. Offline tests never call it.
    static func requestReadAccess(in store: HKHealthStore) async -> AuthorizationOutcome {
        guard HKHealthStore.isHealthDataAvailable() else { return .unsupported }
        do {
            try Task.checkCancellation()
            try await store.requestAuthorization(toShare: shareTypes, read: readTypes())
            try Task.checkCancellation()
            return .completed
        } catch is CancellationError {
            return .cancelled
        } catch let error as HKError where error.code == .errorUserCanceled {
            return .cancelled
        } catch {
            return .failed
        }
    }

    static func fullSampleQuery(
        type: HKSampleType,
        window: Range<Date>,
        limit: Int,
        completion: @escaping @Sendable ([HKSample]?, (any Error)?) -> Void
    ) -> HKSampleQuery {
        let predicate = HKQuery.predicateForSamples(
            withStart: window.lowerBound, end: window.upperBound, options: .strictEndDate
        )
        let latestFirst = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        return HKSampleQuery(
            sampleType: type, predicate: predicate, limit: limit, sortDescriptors: [latestFirst]
        ) { _, samples, error in
            completion(samples, error)
        }
    }

    static func incrementalSampleQuery(
        type: HKSampleType,
        anchor: HKQueryAnchor?,
        limit: Int,
        completion: @escaping @Sendable ([HKSample]?, [HKDeletedObject]?, HKQueryAnchor?, (any Error)?) -> Void
    ) -> HKAnchoredObjectQuery {
        HKAnchoredObjectQuery(type: type, predicate: nil, anchor: anchor, limit: limit) { _, added, removed, next, error in
            completion(added, removed, next, error)
        }
    }

    static func heartRateMotionHint(for sample: HKQuantitySample) -> MotionHint {
        guard sample.quantityType.identifier == QuantityKind.heartRate.identifier.rawValue,
              let rawValue = (sample.metadata?[HKMetadataKeyHeartRateMotionContext] as? NSNumber)?.intValue else {
            return .unknown
        }
        switch rawValue {
        case HKHeartRateMotionContext.active.rawValue: return .active
        case HKHeartRateMotionContext.sedentary.rawValue: return .sedentary
        default: return .unknown
        }
    }

    static func heartbeatQuery(
        for series: HKHeartbeatSeriesSample,
        receive: @escaping @Sendable (HeartbeatEvent) -> Void
    ) -> HKHeartbeatSeriesQuery {
        HKHeartbeatSeriesQuery(heartbeatSeries: series) { _, offset, gap, done, error in
            if error != nil {
                receive(.failed(.queryFailed))
            } else {
                receive(.beat(offset: offset, precededByGap: gap, done: done))
            }
        }
    }

    static func normalize(
        _ sample: HKQuantitySample,
        as kind: QuantityKind,
        observedAt: Date,
        source: String?,
        in window: Range<Date>
    ) throws -> QuantityObservation? {
        guard sample.quantityType.identifier == kind.identifier.rawValue else { throw ProbeIssue.typeMismatch }
        guard sample.quantity.is(compatibleWith: kind.unit) else { throw ProbeIssue.unitMismatch }
        let observation = try QuantityObservation(
            id: sample.uuid, kind: kind, value: sample.quantity.doubleValue(for: kind.unit),
            start: sample.startDate, end: sample.endDate, observedAt: observedAt,
            source: source
        )
        // HealthKit predicate behavior is separate from the App's half-open end-date contract.
        return window.contains(observation.end) ? observation : nil
    }
}
