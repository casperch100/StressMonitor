import StressDomain
import StressPresentation

/// Synthetic sample states for the prototype only. No real health data.
public struct SampleScreen: Sendable {
    public let name: String
    public let status: Status
    public let direction: Direction?
    public let reading: RangeGaugeModel?
    public let measured: String
    public let heartRate: Int?
    public let resting: Int?

    public static let within = SampleScreen(
        name: "within", status: .ready, direction: .within,
        reading: RangeGaugeModel(status: .ready, direction: .within, value: 43, lower: 37, upper: 51, median: 44),
        measured: "今天 5:10", heartRate: 68, resting: 56)
    public static let above = SampleScreen(
        name: "above", status: .ready, direction: .above,
        reading: RangeGaugeModel(status: .ready, direction: .above, value: 58, lower: 37, upper: 51, median: 44),
        measured: "今天 5:10", heartRate: 64, resting: 56)
    public static let stale = SampleScreen(
        name: "stale", status: .stale, direction: nil,
        reading: RangeGaugeModel(status: .stale, direction: nil, value: 43, lower: 37, upper: 51, median: 44),
        measured: "今天 1:42", heartRate: 68, resting: 56)
    public static let building = SampleScreen(
        name: "building", status: .buildingBaseline, direction: nil,
        reading: RangeGaugeModel(status: .buildingBaseline, direction: nil, value: 43, lower: nil, upper: nil, median: nil),
        measured: "今天 5:10", heartRate: 68, resting: 56)
    public static let paused = SampleScreen(
        name: "paused", status: .paused, direction: nil, reading: nil,
        measured: "", heartRate: nil, resting: nil)
}
