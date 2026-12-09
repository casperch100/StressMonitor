import Foundation
import StressDomain

/// RQ-026 / DC-07. A minimal payload for the synthetic companion demo.
public struct WatchDemoSummary: Codable, Equatable, Sendable {
    public static let contextKey = "stressMonitor.syntheticSummary.v1"

    public let schema: Int
    public let status: Status
    public let direction: Direction?
    public let hrv: Double?
    public let lower: Double?
    public let upper: Double?
    public let measuredAt: Date?
    public let calculatedAt: Date

    public init?(_ assessment: Assessment) {
        guard assessment.specVersion == "\(Analysis.specVersion)/\(ResearchPolicy.synthetic.version)" else { return nil }
        schema = 1
        status = assessment.status
        direction = assessment.direction
        hrv = assessment.value
        lower = assessment.baseline?.lower
        upper = assessment.baseline?.upper
        measuredAt = assessment.measuredAt
        calculatedAt = assessment.calculatedAt
    }

    /// BR-07, BR-08. Freshness follows the measurement time at display time, not the sender's calculation.
    public func isStale(at now: Date, freshFor: TimeInterval = ResearchPolicy.synthetic.freshFor) -> Bool {
        guard let measuredAt else { return false }
        return now.timeIntervalSince(measuredAt) > freshFor
    }

    /// IFD-05. The newest calculation wins, so a restored companion context cannot hide a newer local result.
    public static func companion(_ companion: Self, isNewerThan local: Self?) -> Bool {
        guard let local else { return true }
        return companion.calculatedAt >= local.calculatedAt
    }

    public static func decode(_ data: Data) -> Self? {
        guard let summary = try? JSONDecoder().decode(Self.self, from: data),
              summary.schema == 1 else { return nil }
        return summary
    }
}
