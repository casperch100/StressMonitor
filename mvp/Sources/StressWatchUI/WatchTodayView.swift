#if os(watchOS)
import Foundation
import SwiftUI
import StressApplication
import StressDomain
import StressInfrastructure
import StressPresentation

public struct WatchTodayView: View {
    public struct Options: Sendable {
        /// When false, the restored or live companion context is ignored.
        public var usesCompanion: Bool
        /// Removes the Watch's local synthetic store before the first refresh.
        public var resetsLocalDemo: Bool
        /// ADR-012. The local synthetic demo exists only for Debug UI tests; people never see it.
        public var localDemo: Bool

        public init(usesCompanion: Bool = true, resetsLocalDemo: Bool = false, localDemo: Bool = false) {
            self.usesCompanion = usesCompanion
            self.resetsLocalDemo = resetsLocalDemo
            self.localDemo = localDemo
        }

        /// ADR-012. Debug builds only: `-watchDemoLocalOnly` isolates the local synthetic demo, `-watchDemoLocal`
        /// adds it next to the iPhone summary. Parsed here because the package, not the app target, defines DEBUG.
        public static func fromLaunchArguments(_ arguments: [String] = ProcessInfo.processInfo.arguments) -> Options {
            #if DEBUG
            if arguments.contains("-watchIgnoreCompanion") { return Options(usesCompanion: false) }
            let localOnly = arguments.contains("-watchDemoLocalOnly")
            return Options(usesCompanion: !localOnly, resetsLocalDemo: localOnly,
                           localDemo: localOnly || arguments.contains("-watchDemoLocal"))
            #else
            return Options()
            #endif
        }
    }

    private enum Source: String { case phone, local }

    private let options: Options
    @StateObject private var connection = WatchDemoConnection()
    @State private var service: MVPService?
    @State private var localSummary: WatchDemoSummary?
    @State private var loadFailed = false
    @State private var showsComparison = false
    @Environment(\.scenePhase) private var scenePhase

    public init(options: Options = Options()) {
        self.options = options
    }

    // P1-1. Compare the companion summary with the local result instead of always preferring it.
    private var displayed: (summary: WatchDemoSummary, source: Source)? {
        if options.usesCompanion, let phone = connection.received,
           WatchDemoSummary.companion(phone, isNewerThan: localSummary) {
            return (phone, .phone)
        }
        return localSummary.map { ($0, .local) }
    }

    public var body: some View {
        NavigationStack {
            // P1-2. Re-evaluate freshness while the app stays open.
            TimelineView(.everyMinute) { context in
                ScrollView {
                    content(now: context.date)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                }
            }
            .navigationTitle("今日")
        }
        .task { await start() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refreshLocal() } }
        }
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let shown = displayed {
                let summary = shown.summary
                let stale = summary.isStale(at: now)
                // BR-14, BR-16. Synthetic label, source and calculation time share one line on the first screen.
                Text(sourceLine(shown.source, summary))
                    .font(.caption2).foregroundStyle(.secondary)
                    .accessibilityIdentifier(
                        "watchDemo.source.\(shown.source.rawValue).\(Int(summary.calculatedAt.timeIntervalSince1970))"
                    )
                Text(headline(summary, stale: stale)).font(.headline).accessibilityAddTraits(.isHeader)
                // BR-18. Position against the person's own range; never a score.
                RangeGauge(model: gauge(summary, stale: stale), compact: true)
                if let value = summary.hrv {
                    Text("HRV \(value, format: .number.precision(.fractionLength(0...1))) 毫秒")
                        .monospacedDigit()
                }
                if let date = summary.measuredAt {
                    Text("量測 \(DisplayTime.text(date, now: now))")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("沒有可用的量測時間").font(.caption)
                }
                // RQ-039. The synthetic heart rate with its own time; the row is absent when there is none.
                if let rate = summary.heartRate, let at = summary.heartRateMeasuredAt {
                    Text("心率 \(rate) 下／分 · \(DisplayTime.text(at, now: now))")
                        .font(.caption).monospacedDigit().foregroundStyle(.secondary)
                        .accessibilityIdentifier("watchDemo.heartRate")
                }
                // BR-20. Only a synthetic count from the demo; the row is absent when there is none.
                if let steps = summary.steps {
                    Text("步數 \(StepsDisplay.digits(steps))")
                        .font(.caption).monospacedDigit().foregroundStyle(.secondary)
                        .accessibilityIdentifier("watchDemo.steps")
                }
                Button {
                    showsComparison.toggle()
                } label: {
                    Label(showsComparison ? "收起比較依據" : "比較依據",
                          systemImage: showsComparison ? "chevron.up" : "chevron.down")
                        .font(.caption)
                }
                if showsComparison {
                    VStack(alignment: .leading, spacing: 6) {
                        if let lower = summary.lower, let upper = summary.upper {
                            Text("\(summary.provenance == .health ? String(localized: "參考範圍") : String(localized: "示範參考範圍")) \(lower, format: .number.precision(.fractionLength(0...1)))–\(upper, format: .number.precision(.fractionLength(0...1))) 毫秒")
                        }
                        if stale {
                            Text("這筆量測已超過示範的有效時間，不作為目前狀態。")
                        } else {
                            Text(summary.provenance == .health
                                 ? (summary.direction == nil ? "這筆資料目前不跟你的平常比較。" : "以這筆量測與你相似情況下的平常範圍比較。")
                                 : (summary.direction == nil ? "這筆資料無法與示範基準比較。" : "以量測值與示範歷史的常見範圍比較。"))
                        }
                        Text("HRV 會受多種因素影響。")
                    }
                    .font(.caption)
                }
            } else if !options.localDemo {
                // ADR-011. Nothing from the iPhone yet, or it was withdrawn.
                Text("請在 iPhone 開啟 StressMonitor")
                    .font(.headline)
                    .accessibilityIdentifier("watchDemo.empty")
                Text("手錶會顯示 iPhone 最近一次讀取的摘要。").font(.caption).foregroundStyle(.secondary)
            } else if loadFailed {
                Text("合成資料 · 示範").font(.caption2).foregroundStyle(.secondary)
                Text("目前無法載入示範資料。")
            } else {
                Text("合成資料 · 示範").font(.caption2).foregroundStyle(.secondary)
                ProgressView("載入示範")
            }
        }
    }

    private func sourceLine(_ source: Source, _ summary: WatchDemoSummary) -> String {
        let time = summary.calculatedAt.formatted(date: .omitted, time: .shortened)
        // ADR-011. Real data says where it came from; synthetic data (Debug tests) stays labelled synthetic.
        if source == .phone, summary.provenance == .health {
            return "\(String(localized: "Apple 健康")) · \(String(localized: "來自 iPhone")) · \(time)"
        }
        let name = source == .phone ? String(localized: "來自 iPhone 的示範") : String(localized: "手錶本機示範")
        return "\(String(localized: "合成資料")) · \(name) · \(time)"
    }

    // BR-18. A stale reading is shown hollow; the median is not part of the Watch payload.
    private func gauge(_ summary: WatchDemoSummary, stale: Bool) -> RangeGaugeModel {
        RangeGaugeModel(status: stale ? .stale : summary.status, direction: summary.direction,
                        value: summary.hrv, lower: summary.lower, upper: summary.upper, median: nil)
    }

    private func start() async {
        if options.usesCompanion { connection.activate() }
        guard options.localDemo, service == nil else { return }
        guard let directory = try? LocalStore.appDirectory(for: "watch-synthetic") else {
            loadFailed = true
            return
        }
        if options.resetsLocalDemo { try? FileManager.default.removeItem(at: directory) }
        service = MVPService(provider: MockHealthDataProvider(), store: LocalStore(directory: directory), policy: .synthetic)
        await refreshLocal()
    }

    private func refreshLocal() async {
        guard let service else { return }
        let dashboard = await service.refresh()
        // P3-8. A storage failure is reported as a load failure, not as a comparison result.
        loadFailed = dashboard.storageFailed
        localSummary = dashboard.storageFailed ? nil : WatchDemoSummary(dashboard)
    }

    // P3-8. Same wording as the iPhone summary; staleness is re-evaluated on the Watch (P1-2).
    private func headline(_ summary: WatchDemoSummary, stale: Bool) -> String {
        stale ? Status.stale.title : AssessmentText.summary(status: summary.status, direction: summary.direction)
    }
}
#endif
