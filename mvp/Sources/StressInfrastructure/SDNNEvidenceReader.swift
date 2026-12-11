#if DEBUG && os(iOS)
import Foundation
@preconcurrency import HealthKit
import StressApplication

// ADR-009 plan D, docs/30. Debug builds only. Reads the types the app already requests (SDNN and heart rate),
// counts them on the device and returns counts only. Nothing is saved, exported, logged or sent anywhere.
public struct SDNNEvidenceReader: Sendable {
    public enum Outcome: Sendable {
        case counted(SDNNContextEvidenceSummary)
        case unavailable
        case failed
    }

    public init() {}

    public func summarize(days: Int, asOf: Date, calendar: Calendar) async -> Outcome {
        guard HKHealthStore.isHealthDataAvailable(),
              let sdnnType = HKQuantityType.quantityType(forIdentifier: .heartRateVariabilitySDNN),
              let heartType = HKQuantityType.quantityType(forIdentifier: .heartRate)
        else { return .unavailable }
        let since = asOf.addingTimeInterval(-TimeInterval(days) * 86_400)
        let window = HKQuery.predicateForSamples(withStart: since, end: asOf, options: .strictStartDate)
        let store = HKHealthStore()
        do {
            let sdnnSamples = try await samples(of: sdnnType, in: window, store: store)
            let heartSamples = try await samples(of: heartType, in: window, store: store)
            let sdnn = sdnnSamples.map {
                EvidenceSDNN(start: $0.startDate, end: $0.endDate,
                             osVersion: Self.version($0.sourceRevision.operatingSystemVersion),
                             deviceModel: $0.sourceRevision.productType ?? "unknown")
            }
            let heart = heartSamples.map {
                EvidenceHeartSample(start: $0.startDate, motion: Self.motion($0.metadata))
            }
            return .counted(SDNNContextEvidence.summarize(sdnn: sdnn, heart: heart, calendar: calendar))
        } catch {
            return .failed
        }
    }

    private static func version(_ version: OperatingSystemVersion) -> String {
        version.patchVersion == 0 ? "\(version.majorVersion).\(version.minorVersion)"
                                  : "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
    }

    private static func motion(_ metadata: [String: Any]?) -> EvidenceMotion {
        guard let raw = (metadata?[HKMetadataKeyHeartRateMotionContext] as? NSNumber)?.intValue,
              let context = HKHeartRateMotionContext(rawValue: raw)
        else { return .notSet }
        switch context {
        case .sedentary: return .sedentary
        case .active: return .active
        default: return .notSet
        }
    }

    private func samples(of type: HKQuantityType, in window: NSPredicate, store: HKHealthStore) async throws -> [HKQuantitySample] {
        try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: window, limit: HKObjectQueryNoLimit,
                                      sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]) { _, results, error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume(returning: (results as? [HKQuantitySample]) ?? []) }
            }
            store.execute(query)
        }
    }
}
#endif
