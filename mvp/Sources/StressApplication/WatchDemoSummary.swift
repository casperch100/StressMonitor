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

    public static func decode(_ data: Data) -> Self? {
        guard let summary = try? JSONDecoder().decode(Self.self, from: data),
              summary.schema == 1 else { return nil }
        return summary
    }
}
