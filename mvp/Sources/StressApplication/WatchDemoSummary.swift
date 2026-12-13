import Foundation
import StressDomain

/// RQ-026 / DC-07 / ADR-011. A minimal summary the iPhone sends to the person's own paired Watch.
/// Real data is labelled Apple Health; synthetic data (Debug tests only, ADR-012) stays labelled synthetic.
public struct WatchDemoSummary: Codable, Equatable, Sendable {
    public static let contextKey = "stressMonitor.summary.v2"
    /// P3-7. Carries no data; marks that the iPhone withdrew its summary (paused, cleared or nothing to show).
    public static let retractedKey = "stressMonitor.summary.retracted.v2"

    public let schema: Int
    public let provenance: DataProvenance
    public let status: Status
    public let direction: Direction?
    public let hrv: Double?
    public let lower: Double?
    public let upper: Double?
    public let measuredAt: Date?
    public let calculatedAt: Date
    /// BR-20. Today's step count so far, when there is one.
    public let steps: Int?
    /// RQ-039. The latest heart rate and its own measurement time.
    public let heartRate: Int?
    public let heartRateMeasuredAt: Date?

    /// ADR-011. Paused data never leaves the iPhone. A synthetic summary still needs the synthetic policy (P2-5);
    /// a real summary is always labelled Apple Health, whatever policy analysed it.
    public init?(_ dashboard: Dashboard) {
        let assessment = dashboard.current
        guard !dashboard.paused else { return nil }
        // Nothing to show: the iPhone retracts instead of sending an empty summary.
        let hasSteps: Bool = { if case .count = dashboard.steps { return true } else { return false } }()
        guard assessment.value != nil || dashboard.heartRate?.value != nil || hasSteps else { return nil }
        if dashboard.provenance == .synthetic {
            guard assessment.specVersion == "\(Analysis.specVersion)/\(ResearchPolicy.synthetic.version)" else { return nil }
        }
        schema = 2
        provenance = dashboard.provenance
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
    /// Real data has no approved freshness parameter (ADR-009), so the Watch shows its status and time as sent.
    public func isStale(at now: Date, freshFor: TimeInterval = ResearchPolicy.synthetic.freshFor) -> Bool {
        guard provenance == .synthetic, let measuredAt else { return false }
        return now.timeIntervalSince(measuredAt) > freshFor
    }

    /// IFD-05. The newest calculation wins, so a restored companion context cannot hide a newer local result.
    public static func companion(_ companion: Self, isNewerThan local: Self?) -> Bool {
        guard let local else { return true }
        return companion.calculatedAt >= local.calculatedAt
    }

    public static func decode(_ data: Data) -> Self? {
        guard let summary = try? JSONDecoder().decode(Self.self, from: data),
              summary.schema == 2 else { return nil }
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
