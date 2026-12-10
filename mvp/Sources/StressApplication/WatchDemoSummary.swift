import Foundation
import StressDomain

/// RQ-026 / DC-07. A minimal payload for the synthetic companion demo.
public struct WatchDemoSummary: Codable, Equatable, Sendable {
    public static let contextKey = "stressMonitor.syntheticSummary.v1"
    /// P3-7. Carries no data; marks that the iPhone withdrew its synthetic summary.
    public static let retractedKey = "stressMonitor.syntheticSummary.retracted.v1"

    public let schema: Int
    public let status: Status
    public let direction: Direction?
    public let hrv: Double?
    public let lower: Double?
    public let upper: Double?
    public let measuredAt: Date?
    public let calculatedAt: Date
    /// BR-20. Today's synthetic step count, when the synthetic source has one. Never from real health data.
    public let steps: Int?
    /// RQ-039. The synthetic heart rate and its own measurement time. Never from real health data.
    public let heartRate: Int?
    public let heartRateMeasuredAt: Date?

    /// P2-5. Requires both a synthetic provider and the synthetic policy. The policy alone does not prove
    /// the data source, so real health data analysed with the synthetic policy is still refused.
    public init?(_ dashboard: Dashboard) {
        let assessment = dashboard.current
        guard dashboard.provenance == .synthetic,
              assessment.specVersion == "\(Analysis.specVersion)/\(ResearchPolicy.synthetic.version)" else { return nil }
        schema = 1
        status = assessment.status
        direction = assessment.direction
        hrv = assessment.value
        lower = assessment.baseline?.lower
        upper = assessment.baseline?.upper
        measuredAt = assessment.measuredAt
        calculatedAt = assessment.calculatedAt
        if case .count(let count, _) = dashboard.steps { steps = count } else { steps = nil }
        heartRate = dashboard.heartRate?.value.map { Int($0.rounded()) }
        heartRateMeasuredAt = dashboard.heartRate?.end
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

/// IFD-05 / P3-7. What the Watch takes from the latest application context. Kept pure so the
/// acceptance rules run in MVPChecks; `WatchDemoConnection` only forwards the system callbacks.
public enum WatchDemoContext: Equatable, Sendable {
    case summary(WatchDemoSummary)
    case retracted

    /// Unknown, corrupt or unsupported contexts change nothing.
    public init?(_ context: [String: Any]) {
        if let data = context[WatchDemoSummary.contextKey] as? Data {
            guard let summary = WatchDemoSummary.decode(data) else { return nil }
            self = .summary(summary)
        } else if context[WatchDemoSummary.retractedKey] as? Bool == true {
            self = .retracted
        } else {
            return nil
        }
    }

    /// A retraction always clears the iPhone summary; an older summary cannot replace a newer one.
    public func applied(to current: WatchDemoSummary?) -> WatchDemoSummary? {
        switch self {
        case .retracted:
            return nil
        case .summary(let summary):
            if let current, current.calculatedAt > summary.calculatedAt { return current }
            return summary
        }
    }
}
