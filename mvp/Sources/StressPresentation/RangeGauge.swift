import SwiftUI

/// BR-18 / BR-19. A drafting-style scale: hairline, ticks, the person's reference band and one mark for today.
/// Position and shape carry the state (solid inside, ringed outside, hollow when old); colour does not.
public struct RangeGauge: View {
    public let model: RangeGaugeModel
    public var compact = false
    private let palette: Palette?
    @Environment(\.colorScheme) private var scheme
    @ScaledMetric(relativeTo: .caption2) private var scale: CGFloat = 1

    public init(model: RangeGaugeModel, compact: Bool = false, palette: Palette? = nil) {
        self.model = model
        self.compact = compact
        self.palette = palette
    }

    private var colors: Palette { palette ?? (scheme == .dark ? .dark : .light) }

    public var body: some View {
        if let value = model.value {
            let dot: CGFloat = (compact ? 10 : 20) * scale
            let bandHeight: CGFloat = (compact ? 8 : 18) * scale
            let y: CGFloat = (compact ? 14 : 26) * scale
            GeometryReader { proxy in
                let width = proxy.size.width
                let x = { (v: Double) in model.position(v) * width }
                ZStack(alignment: .topLeading) {
                    Path { p in p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: width, y: y)) }
                        .stroke(colors.hairline, style: StrokeStyle(lineWidth: 0.75, dash: model.hasBand ? [] : [3, 3]))
                    Path { p in
                        let span = model.domain
                        var t = (span.lowerBound / 5).rounded(.up) * 5
                        while t <= span.upperBound {
                            p.move(to: CGPoint(x: x(t), y: y))
                            p.addLine(to: CGPoint(x: x(t), y: y + (compact ? 4 : 8) * scale))
                            t += 5
                        }
                    }
                    .stroke(colors.hairline, lineWidth: 0.75)
                    if let lower = model.lower, let upper = model.upper {
                        RoundedRectangle(cornerRadius: bandHeight / 2)
                            .fill(colors.band)
                            .frame(width: max(x(upper) - x(lower), bandHeight), height: bandHeight)
                            .offset(x: x(lower), y: y - bandHeight / 2)
                        if let median = model.median {
                            Rectangle().fill(colors.secondary.opacity(0.7))
                                .frame(width: 1, height: bandHeight)
                                .offset(x: x(median), y: y - bandHeight / 2)
                        }
                        if !compact {
                            edgeLabel(lower, at: x(lower), y: y + 22 * scale)
                            edgeLabel(upper, at: x(upper), y: y + 22 * scale)
                        }
                    }
                    mark(size: dot).offset(x: x(value) - dot / 2, y: y - dot / 2)
                }
            }
            .frame(height: (compact ? 26 : 68) * scale)
            .accessibilityElement()
            .accessibilityLabel(model.spoken)
        }
    }

    @ViewBuilder private func mark(size: CGFloat) -> some View {
        switch model.mode {
        case .stale:
            Circle().strokeBorder(colors.ink, lineWidth: 1.5).frame(width: size, height: size)
        case .above, .below:
            ZStack {
                Circle().strokeBorder(colors.ink.opacity(0.55), lineWidth: 1).frame(width: size + 8, height: size + 8)
                Circle().fill(colors.ink).frame(width: size, height: size)
            }
            .frame(width: size, height: size)
        default:
            Circle().fill(colors.ink).frame(width: size, height: size)
        }
    }

    private func edgeLabel(_ v: Double, at x: CGFloat, y: CGFloat) -> some View {
        Text(v, format: .number.precision(.fractionLength(0...1)))
            .font(.caption2).monospacedDigit()
            .foregroundStyle(colors.secondary)
            .fixedSize()
            .position(x: x, y: y + 6)
    }
}
