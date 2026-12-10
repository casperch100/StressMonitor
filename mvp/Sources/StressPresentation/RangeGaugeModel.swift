import Foundation
import StressDomain

/// DC-10 / BR-18. Where today's HRV sits against the person's own reference range.
/// A position on a scale, never a score: the span follows the data, not 0–100, and no new number is made.
public struct RangeGaugeModel: Equatable, Sendable {
    public enum Mode: Sendable { case within, above, below, noBaseline, stale, hidden }

    public let mode: Mode
    public let value: Double?
    public let lower: Double?
    public let upper: Double?
    public let median: Double?

    public init(status: Status, direction: Direction?, value: Double?,
                lower: Double?, upper: Double?, median: Double?) {
        guard let value, value.isFinite else {
            self.init(mode: .hidden, value: nil, band: nil)
            return
        }
        let band = Self.validBand(lower: lower, upper: upper, median: median)
        switch status {
        case .ready:
            switch direction {
            case .within: self.init(mode: .within, value: value, band: band)
            case .above: self.init(mode: .above, value: value, band: band)
            case .below: self.init(mode: .below, value: value, band: band)
            case nil: self.init(mode: .hidden, value: nil, band: nil)
            }
        case .stale:
            self.init(mode: .stale, value: value, band: band)
        case .buildingBaseline, .policyUnavailable:
            self.init(mode: .noBaseline, value: value, band: nil)
        case .paused, .sourceUnavailable, .unavailable, .noVisibleSamples, .invalidData, .contextExcluded:
            self.init(mode: .hidden, value: nil, band: nil)
        }
    }

    public init(_ assessment: Assessment) {
        self.init(status: assessment.status, direction: assessment.direction, value: assessment.value,
                  lower: assessment.baseline?.lower, upper: assessment.baseline?.upper,
                  median: assessment.baseline?.median)
    }

    private init(mode: Mode, value: Double?, band: (lower: Double, upper: Double, median: Double?)?) {
        self.mode = mode
        self.value = value
        lower = band?.lower
        upper = band?.upper
        median = band?.median
    }

    private static func validBand(lower: Double?, upper: Double?, median: Double?) -> (lower: Double, upper: Double, median: Double?)? {
        guard let lower, let upper, lower.isFinite, upper.isFinite, lower <= upper else { return nil }
        return (lower, upper, median.flatMap { $0.isFinite ? $0 : nil })
    }

    public var isVisible: Bool { mode != .hidden }
    public var hasBand: Bool { lower != nil && upper != nil }

    /// Visible span: the value and the range with 0.75 x the range (at least 4 ms) around them.
    /// Without a range it is the value plus or minus 15 ms.
    public var domain: ClosedRange<Double> {
        guard let value else { return 0...1 }
        guard let lower, let upper else { return (value - 15)...(value + 15) }
        let pad = max((upper - lower) * 0.75, 4)
        return (min(value, lower) - pad)...(max(value, upper) + pad)
    }

    /// 0…1 along the scale, clamped.
    public func position(_ x: Double) -> Double {
        let span = domain
        return min(max((x - span.lowerBound) / (span.upperBound - span.lowerBound), 0), 1)
    }

    /// Text equivalent for VoiceOver. Empty when the gauge is hidden.
    public var spoken: String {
        guard let value else { return "" }
        let v = Self.text(value)
        guard let lower, let upper else { return "HRV \(v) 毫秒，還沒有可比較的平常範圍" }
        return "HRV \(v) 毫秒，平常範圍 \(Self.text(lower)) 到 \(Self.text(upper)) 毫秒"
    }

    static func text(_ number: Double) -> String {
        number.formatted(.number.precision(.fractionLength(0...1)))
    }
}
