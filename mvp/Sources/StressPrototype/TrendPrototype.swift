import SwiftUI
import StressPresentation

/// Synthetic week for the trend prototype. A missing day stays missing (BR-12): no zero, no joined line.
public struct SampleDay: Sendable {
    public let label: String
    public let points: [(hour: Double, value: Double)]
    public let isToday: Bool

    public static let week: [SampleDay] = [
        SampleDay(label: "12/4", points: [(8, 48), (13, 46), (19, 44)], isToday: false),
        SampleDay(label: "12/5", points: [(7, 40), (12, 39), (20, 50)], isToday: false),
        SampleDay(label: "12/6", points: [], isToday: false),
        SampleDay(label: "12/7", points: [(8, 43), (11, 45), (15, 41), (21, 47)], isToday: false),
        SampleDay(label: "12/8", points: [(9, 36), (18, 38)], isToday: false),
        SampleDay(label: "12/9", points: [(8, 44), (12, 46), (16, 42), (21, 49)], isToday: false),
        SampleDay(label: "今天", points: [(8, 43), (13, 45), (17, 41)], isToday: true),
    ]
}

/// Two ways to draw the same week against the person's own reference band.
/// A keeps every measurement as a point. B summarises each day as a min–max span with a median mark.
public struct TrendPrototype: View {
    public enum Style: Sendable { case points, ranges }

    public let style: Style
    public let palette: Palette
    private let days = SampleDay.week
    private let lower = 37.0, upper = 51.0, median = 44.0

    public init(style: Style, palette: Palette) {
        self.style = style
        self.palette = palette
    }

    private var domain: ClosedRange<Double> {
        let values = days.flatMap { $0.points.map(\.value) } + [lower, upper]
        return (values.min()! - 5)...(values.max()! + 5)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("示範資料")
                .font(.system(size: 13)).foregroundStyle(palette.secondary)
                .padding(.top, 64)
            Text("近 7 天")
                .font(.system(size: 40, weight: .semibold)).foregroundStyle(palette.ink)
                .padding(.top, 40)
            Text(style == .points ? "每個點是一筆量測，淡色帶是你平常的範圍。"
                                  : "每條是一天的最低到最高，記號是中位數。")
                .font(.system(size: 15)).foregroundStyle(palette.secondary)
                .padding(.top, 10)

            chart.frame(height: 300).padding(.top, 36)

            Rectangle().fill(palette.hairline).frame(height: 0.75).padding(.top, 28)
            VStack(alignment: .leading, spacing: 14) {
                row("今天", "和平常差不多")
                row("12/8", "比平常低")
                row("12/6", "沒有可用的量測")
            }
            .padding(.top, 20)

            Spacer(minLength: 0)
            HStack {
                ForEach(["今日", "趨勢", "設定"], id: \.self) { name in
                    Text(name)
                        .font(.system(size: 13, weight: name == "趨勢" ? .semibold : .regular))
                        .foregroundStyle(name == "趨勢" ? palette.ink : palette.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, 40)
        }
        .padding(.horizontal, 28)
        .frame(width: 402, height: 874, alignment: .topLeading)
        .background(palette.background)
    }

    private func row(_ day: String, _ text: String) -> some View {
        HStack {
            Text(day).font(.system(size: 15)).foregroundStyle(palette.secondary).frame(width: 56, alignment: .leading)
            Text(text).font(.system(size: 17)).foregroundStyle(palette.ink)
        }
    }

    private var chart: some View {
        GeometryReader { proxy in
            let plotW = proxy.size.width - 34, plotH = proxy.size.height - 40
            let column = plotW / CGFloat(days.count)
            let y = { (v: Double) in plotH * (1 - CGFloat((v - domain.lowerBound) / (domain.upperBound - domain.lowerBound))) }
            ZStack(alignment: .topLeading) {
                // The person's reference band, the one shape the whole chart is read against.
                RoundedRectangle(cornerRadius: 8).fill(palette.band)
                    .frame(width: plotW, height: y(lower) - y(upper)).offset(y: y(upper))
                Path { p in p.move(to: CGPoint(x: 0, y: y(median))); p.addLine(to: CGPoint(x: plotW, y: y(median))) }
                    .stroke(palette.secondary.opacity(0.6), style: StrokeStyle(lineWidth: 0.75, dash: [2, 3]))
                bandLabel(upper, y: y(upper), x: plotW + 6)
                bandLabel(lower, y: y(lower), x: plotW + 6)

                ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                    let left = column * CGFloat(index)
                    if day.points.isEmpty {
                        // A gap stays visible and is named, never filled.
                        Text("無資料").font(.system(size: 11)).foregroundStyle(palette.secondary)
                            .position(x: left + column / 2, y: plotH / 2)
                    } else if style == .points {
                        ForEach(Array(day.points.enumerated()), id: \.offset) { _, point in
                            dot(day.isToday).position(x: left + column * CGFloat(point.hour / 24), y: y(point.value))
                        }
                    } else {
                        let values = day.points.map(\.value)
                        let mid = values.sorted()[values.count / 2]
                        let high = values.max()!, low = values.min()!
                        Capsule().fill(day.isToday ? Color.clear : palette.ink.opacity(0.85))
                            .overlay(Capsule().strokeBorder(palette.ink, lineWidth: day.isToday ? 1.5 : 0))
                            .frame(width: 12, height: max(y(low) - y(high), 12))
                            .position(x: left + column / 2, y: (y(low) + y(high)) / 2)
                        Rectangle().fill(day.isToday ? palette.ink : palette.background)
                            .frame(width: 12, height: 1.5).position(x: left + column / 2, y: y(mid))
                    }
                    Text(day.label).font(.system(size: 11, weight: day.isToday ? .semibold : .regular))
                        .foregroundStyle(day.isToday ? palette.ink : palette.secondary)
                        .position(x: left + column / 2, y: plotH + 22)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("近 7 天的 HRV，平常範圍 \(Int(lower)) 到 \(Int(upper)) 毫秒，12/6 沒有資料")
    }

    @ViewBuilder private func dot(_ isToday: Bool) -> some View {
        if isToday { Circle().strokeBorder(palette.ink, lineWidth: 1.5).frame(width: 9, height: 9) }
        else { Circle().fill(palette.ink).frame(width: 9, height: 9) }
    }

    private func bandLabel(_ v: Double, y: CGFloat, x: CGFloat) -> some View {
        Text(v, format: .number.precision(.fractionLength(0...1)))
            .font(.system(size: 11)).monospacedDigit().foregroundStyle(palette.secondary)
            .fixedSize().position(x: x + 12, y: y)
    }
}
