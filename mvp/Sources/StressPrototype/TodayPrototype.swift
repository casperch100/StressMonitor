import SwiftUI
import StressDomain
import StressPresentation

/// iPhone 今日. One idea per screen: where today sits against your own usual range.
/// Panels are gone; hierarchy comes from type size, whitespace and one hairline.
public struct TodayPrototype: View {
    public let sample: SampleScreen
    public let palette: Palette

    public init(sample: SampleScreen, palette: Palette) {
        self.sample = sample
        self.palette = palette
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // BR-14 / BR-16: the synthetic label and sync state stay visible, as one quiet line.
            Text("示範資料 · 已送出給 Apple Watch")
                .font(.system(size: 13)).foregroundStyle(palette.secondary)
                .padding(.top, 64)

            Text(AssessmentText.summary(status: sample.status, direction: sample.direction))
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 72)

            if let reading = sample.reading {
                RangeGauge(model: reading, palette: palette)
                    .padding(.top, 36)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(reading.value ?? 0, format: .number.precision(.fractionLength(0...1)))
                        .font(.system(size: 34, weight: .regular)).monospacedDigit()
                    Text("毫秒").font(.system(size: 15)).foregroundStyle(palette.secondary)
                    Spacer()
                    Text(sample.measured).font(.system(size: 15)).foregroundStyle(palette.secondary)
                }
                .foregroundStyle(palette.ink)
                .padding(.top, 20)
            } else {
                Text("重新開始讀取後，這裡會顯示今天落在平常範圍的哪裡。")
                    .font(.system(size: 17)).foregroundStyle(palette.secondary)
                    .padding(.top, 20)
            }

            Rectangle().fill(palette.hairline).frame(height: 0.75).padding(.top, 44)

            HStack(alignment: .top, spacing: 0) {
                stat("心率", sample.heartRate)
                stat("靜息心率", sample.resting)
            }
            .padding(.top, 20)

            Text("查看近 7 天")
                .font(.system(size: 17)).foregroundStyle(palette.accent)
                .padding(.top, 40)

            Spacer(minLength: 0)

            HStack {
                ForEach(["今日", "趨勢", "設定"], id: \.self) { name in
                    Text(name)
                        .font(.system(size: 13, weight: name == "今日" ? .semibold : .regular))
                        .foregroundStyle(name == "今日" ? palette.ink : palette.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, 40)
        }
        .padding(.horizontal, 28)
        .frame(width: 402, height: 874, alignment: .topLeading)
        .background(palette.background)
    }

    private func stat(_ title: String, _ value: Int?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 13)).foregroundStyle(palette.secondary)
            if let value {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(value)").font(.system(size: 22)).monospacedDigit()
                    Text("下／分").font(.system(size: 13)).foregroundStyle(palette.secondary)
                }
                .foregroundStyle(palette.ink)
            } else {
                Text("—").font(.system(size: 22)).foregroundStyle(palette.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
