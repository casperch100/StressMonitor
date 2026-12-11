import Foundation

// ADR-009 plan D, docs/30. A pure counting helper for the owner's own device evidence run.
// It never feeds an assessment, a baseline or any product behaviour, and it keeps counts only:
// no sample, value, identifier or timestamp is retained in the result.

public enum EvidenceMotion: Sendable, Equatable {
    case sedentary, active, notSet
}

public struct EvidenceSDNN: Sendable, Equatable {
    public let start: Date
    public let end: Date
    public let osVersion: String
    public let deviceModel: String

    public init(start: Date, end: Date, osVersion: String, deviceModel: String) {
        self.start = start
        self.end = end
        self.osVersion = osVersion
        self.deviceModel = deviceModel
    }
}

public struct EvidenceHeartSample: Sendable, Equatable {
    public let start: Date
    public let motion: EvidenceMotion

    public init(start: Date, motion: EvidenceMotion) {
        self.start = start
        self.motion = motion
    }
}

public struct SDNNContextEvidenceSummary: Sendable, Equatable {
    public var total = 0
    /// At least one heart-rate sample starts in the look-back window or inside the SDNN sample.
    public var withHeartSample = 0
    public var noHeartSample = 0
    /// Every heart-rate sample in the window is sedentary.
    public var sedentaryOnly = 0
    /// At least one heart-rate sample in the window is active. This wins over every other class.
    public var anyActive = 0
    /// Every heart-rate sample in the window has no motion context.
    public var notSetOnly = 0
    /// Sedentary and no-context samples together, none active.
    public var sedentaryAndNotSet = 0
    public var byHour = [Int](repeating: 0, count: 24)
    public var byDay: [Date: Int] = [:]
    public var byOSVersion: [String: Int] = [:]
    public var byDeviceModel: [String: Int] = [:]
}

public enum SDNNContextEvidence {
    /// Apple documents `HKHeartRateMotionContext.sedentary` as "the user was still for at least five minutes
    /// before the sample". The look-back is that definition, not a new threshold.
    public static let lookBack: TimeInterval = 300

    public static func summarize(
        sdnn: [EvidenceSDNN], heart: [EvidenceHeartSample],
        lookBack: TimeInterval = SDNNContextEvidence.lookBack, calendar: Calendar
    ) -> SDNNContextEvidenceSummary {
        var summary = SDNNContextEvidenceSummary()
        let ordered = heart.sorted { $0.start < $1.start }

        for sample in sdnn {
            summary.total += 1
            let hour = calendar.component(.hour, from: sample.start)
            if summary.byHour.indices.contains(hour) { summary.byHour[hour] += 1 }
            summary.byDay[calendar.startOfDay(for: sample.start), default: 0] += 1
            summary.byOSVersion[sample.osVersion, default: 0] += 1
            summary.byDeviceModel[sample.deviceModel, default: 0] += 1

            let lower = sample.start.addingTimeInterval(-lookBack)
            var sedentary = 0, active = 0, notSet = 0
            var index = firstIndex(in: ordered, notBefore: lower)
            while index < ordered.count, ordered[index].start <= sample.end {
                switch ordered[index].motion {
                case .sedentary: sedentary += 1
                case .active: active += 1
                case .notSet: notSet += 1
                }
                index += 1
            }

            if sedentary + active + notSet == 0 {
                summary.noHeartSample += 1
                continue
            }
            summary.withHeartSample += 1
            if active > 0 {
                summary.anyActive += 1
            } else if sedentary > 0, notSet == 0 {
                summary.sedentaryOnly += 1
            } else if sedentary == 0 {
                summary.notSetOnly += 1
            } else {
                summary.sedentaryAndNotSet += 1
            }
        }
        return summary
    }

    private static func firstIndex(in ordered: [EvidenceHeartSample], notBefore date: Date) -> Int {
        var low = 0, high = ordered.count
        while low < high {
            let middle = (low + high) / 2
            if ordered[middle].start < date { low = middle + 1 } else { high = middle }
        }
        return low
    }
}
