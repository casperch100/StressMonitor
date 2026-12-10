import SwiftUI
import StressDomain
import StressPresentation

/// Watch 今日 at 46 mm size. Source and calculation time stay on the first screen (BR-16).
public struct WatchPrototype: View {
    public let sample: SampleScreen
    public let palette: Palette

    public init(sample: SampleScreen, palette: Palette) {
        self.sample = sample
        self.palette = palette
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("合成資料 · 手錶本機示範 · 5:28")
                .font(.system(size: 10)).foregroundStyle(palette.secondary)
                .lineLimit(2)
            Text(AssessmentText.summary(status: sample.status, direction: sample.direction))
                .font(.system(size: 22, weight: .semibold)).foregroundStyle(palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
            if let reading = sample.reading {
                RangeGauge(model: reading, compact: true, palette: palette)
                    .padding(.top, 10)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(reading.value ?? 0, format: .number.precision(.fractionLength(0...1)))
                        .font(.system(size: 20)).monospacedDigit()
                    Text("毫秒").font(.system(size: 11)).foregroundStyle(palette.secondary)
                    Spacer()
                    Text(sample.measured).font(.system(size: 11)).foregroundStyle(palette.secondary)
                }
                .foregroundStyle(palette.ink)
                .padding(.top, 4)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12).padding(.top, 36).padding(.bottom, 12)
        .frame(width: 198, height: 242, alignment: .topLeading)
        .background(palette.background)
        .clipShape(RoundedRectangle(cornerRadius: 44, style: .continuous))
    }
}
