import Foundation

public enum Metric: String, Codable, CaseIterable, Sendable {
    case sdnn, heartRate, restingHeartRate, heartbeatSeries, respiratoryRate, oxygenSaturation

    public var unit: String {
        switch self {
        case .sdnn: "ms"
        case .heartRate, .restingHeartRate: "bpm"
        case .heartbeatSeries: ""
        case .respiratoryRate: "br/min"
        case .oxygenSaturation: "%"
        }
    }
}

public enum Context: String, Codable, Sendable {
    case rest, active, unknown
}

public struct Profile: Codable, Equatable, Sendable {
    public let source: String
    public let protocolID: String
    public let context: Context
    public let durationGroup: String

    public init(source: String, protocolID: String, context: Context, durationGroup: String) {
        self.source = source
        self.protocolID = protocolID
        self.context = context
        self.durationGroup = durationGroup
    }

    public var isComparable: Bool {
        context == .rest && !source.isEmpty && !protocolID.isEmpty && !durationGroup.isEmpty
    }
}

public struct Sample: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let metric: Metric
    public let value: Double?
    public let unit: String
    public let start: Date
    public let end: Date
    public let observedAt: Date
    public let profile: Profile?

    public init(id: String, metric: Metric, value: Double?, unit: String,
                start: Date, end: Date, observedAt: Date, profile: Profile? = nil) {
        self.id = id
        self.metric = metric
        self.value = value.flatMap { $0.isFinite ? $0 : nil }
        self.unit = unit
        self.start = start
        self.end = end
        self.observedAt = observedAt
        self.profile = profile
    }

    public var hasFiniteTimestamps: Bool {
        [start, end, observedAt].allSatisfy { $0.timeIntervalSinceReferenceDate.isFinite }
    }

    public func isValid(at time: Date) -> Bool {
        guard !id.isEmpty, metric != .heartbeatSeries, unit == metric.unit, let value, value.isFinite,
              hasFiniteTimestamps, time.timeIntervalSinceReferenceDate.isFinite else { return false }
        // BR-21. A percentage cannot exceed 100; no physiological range is invented here.
        let inRange = (metric == .sdnn ? value >= 0 : value > 0) && (metric != .oxygenSaturation || value <= 100)
        return inRange && start <= end && end <= observedAt && observedAt <= time
    }
}

public enum Availability: String, Codable, Sendable {
    case unknown, observed, noVisibleSamples, noChanges, unavailable, sourceUnavailable
}

public enum Status: String, Codable, Sendable {
    case paused, sourceUnavailable, unavailable, noVisibleSamples, invalidData
    case contextExcluded, policyUnavailable, stale, buildingBaseline, ready
}

public enum Reason: String, Codable, Sendable {
    case paused, sourceUnavailable, queryUnavailable, storageUnavailable, noVisibleSamples, invalidData
    case contextUnknown, activeContext, unsupportedSource, policyUnavailable, stale, baselineInsufficient, baselineFlat
    case belowReference, withinReference, aboveReference
}

public enum Direction: String, Codable, Sendable {
    case below, within, above
}

public struct ResearchPolicy: Sendable {
    public let version: String
    public let lookbackDays: Int
    public let minSamples: Int
    public let minDays: Int
    public let freshFor: TimeInterval

    // RQ-007–009. These values are restricted to the isolated synthetic provider.
    public static let synthetic = Self(version: "fixture-28-v1", lookbackDays: 28,
                                       minSamples: 4, minDays: 3, freshFor: 7_200)
}

public struct Baseline: Codable, Equatable, Sendable {
    public let version: String
    public let lower: Double
    public let median: Double
    public let upper: Double
    public let dayCount: Int
    public let evidence: [String]
}

public struct ClosedScore: Codable, Equatable, Sendable {
    public init() {}

    public init(from decoder: Decoder) throws {
        guard try decoder.singleValueContainer().decodeNil() else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Score is disabled"))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encodeNil()
    }
}

public struct Assessment: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let sampleID: String?
    public let measuredAt: Date?
    public let calculatedAt: Date
    public let specVersion: String
    public let status: Status
    public let reason: Reason
    public let value: Double?
    public let baseline: Baseline?
    public let direction: Direction?
    public private(set) var score = ClosedScore()

    public var evidence: [String] { (baseline?.evidence ?? []) + (sampleID.map { [$0] } ?? []) }

    public func hasSameEvidence(as other: Self) -> Bool {
        sampleID == other.sampleID && measuredAt == other.measuredAt && specVersion == other.specVersion &&
        status == other.status && reason == other.reason && value == other.value &&
        baseline == other.baseline && direction == other.direction
    }
}

public struct SeriesEvidence: Codable, Equatable, Sendable {
    public let beats: Int
    public let gapCount: Int
    public let longestSegment: TimeInterval
    public let sampleID: String?
    public let measuredAt: Date?
    public let observedAt: Date?

    public init(beats: Int, gapCount: Int, longestSegment: TimeInterval,
                sampleID: String? = nil, measuredAt: Date? = nil, observedAt: Date? = nil) {
        self.beats = beats
        self.gapCount = gapCount
        self.longestSegment = longestSegment
        self.sampleID = sampleID
        self.measuredAt = measuredAt
        self.observedAt = observedAt
    }

    public var observationDelay: TimeInterval? {
        guard let measuredAt, let observedAt, observedAt >= measuredAt else { return nil }
        return observedAt.timeIntervalSince(measuredAt)
    }
}
