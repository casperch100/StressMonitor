import Charts
import Foundation
import SwiftUI
import StressApplication
import StressDomain
import StressInfrastructure

@MainActor
private final class AppModel: ObservableObject {
    enum Mode: String, CaseIterable { case synthetic, appleHealth }
    @Published private(set) var mode: Mode = .synthetic
    @Published private(set) var dashboard: Dashboard?
    @Published private(set) var busy = false
    @Published private(set) var accessMessage: String?
    private let demo: MVPService?
    private let live: MVPService?

    init() {
        demo = (try? LocalStore.appDirectory(for: "synthetic")).map {
            MVPService(provider: MockHealthDataProvider(), store: LocalStore(directory: $0), policy: .synthetic)
        }
        #if os(iOS)
        live = (try? LocalStore.appDirectory(for: "healthkit")).map {
            MVPService(provider: HealthKitProvider(), store: LocalStore(directory: $0), policy: nil)
        }
        #else
        live = nil
        #endif
    }

    private var service: MVPService? { mode == .synthetic ? demo : live }
    var canUseAppleHealth: Bool { live != nil }

    func start() async {
        guard dashboard == nil else { return }
        await select(.synthetic)
    }

    func select(_ mode: Mode) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        self.mode = mode
        dashboard = nil
        accessMessage = nil
        guard let service else { return }
        dashboard = await service.dashboard()
        if mode == .synthetic { dashboard = await service.refresh() }
    }

    func refresh() async {
        guard !busy, let service else { return }
        busy = true
        defer { busy = false }
        dashboard = await service.refresh()
    }

    func requestAccess() async {
        guard !busy, mode == .appleHealth, let service else { return }
        busy = true
        defer { busy = false }
        switch await service.authorize() {
        case .completed:
            accessMessage = String(localized: "授權流程完成。各項資料以實際可讀結果為準。")
            dashboard = await service.refresh()
        case .cancelled: accessMessage = String(localized: "已取消授權流程。")
        case .failed: accessMessage = String(localized: "目前無法請求權限。可稍後重試，或在 Apple 健康查看。")
        case .unsupported: accessMessage = String(localized: "這部裝置無法使用 Apple 健康資料。")
        }
    }

    func setPaused(_ paused: Bool) async {
        guard !busy, let service else { return }
        busy = true
        defer { busy = false }
        dashboard = await service.setPaused(paused)
    }

    func clear() async {
        guard !busy, let service else { return }
        busy = true
        defer { busy = false }
        dashboard = await service.clear()
    }
}

public struct StressRootView: View {
    @StateObject private var model = AppModel()
    @State private var tab = Tab.today
    @Environment(\.scenePhase) private var scenePhase

    private enum Tab: Hashable { case today, trends, settings }

    public init() {}

    public var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                today
                    .navigationTitle("今日")
            }
            .tabItem { Label("今日", systemImage: "sun.max") }
            .tag(Tab.today)

            NavigationStack {
                trendPage
                    .navigationTitle("趨勢")
            }
            .tabItem { Label("趨勢", systemImage: "chart.xyaxis.line") }
            .tag(Tab.trends)

            NavigationStack {
                SettingsView(model: model)
                    .navigationTitle("設定")
            }
            .tabItem { Label("設定", systemImage: "gearshape") }
            .tag(Tab.settings)
        }
        .tint(Color.accentColor)
        .overlay {
            // BR-14. Conceal the content before the system captures an inactive scene.
            if scenePhase != .active {
                Rectangle()
                    .fill(.background)
                    .ignoresSafeArea()
                    .overlay { Text("StressMonitor").font(.headline) }
            }
        }
        .accessibilityHidden(scenePhase != .active)
        .task { await model.start() }
        .onChange(of: scenePhase) { _, value in
            if value == .active, model.mode == .synthetic {
                Task { await model.refresh() }
            }
        }
    }

    private var today: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                modeLabel
                if let dashboard = model.dashboard {
                    let current = dashboard.current
                    Panel {
                        Text("最新生理觀察").font(.headline)
                        Label(current.status.title, systemImage: current.status == .ready ? "checkmark.circle" : "info.circle")
                            .font(.title3.weight(.semibold))
                        if let value = current.value {
                            MetricValue(value: value, unit: "ms", name: "心率變異性 SDNN")
                        }
                        Text(current.reason.explanation).foregroundStyle(.secondary)
                        if let measured = current.measuredAt {
                            Label(measured.formatted(date: .abbreviated, time: .shortened), systemImage: "clock")
                                .font(.subheadline)
                                .accessibilityLabel(Text("測量時間 \(measured.formatted(date: .abbreviated, time: .shortened))"))
                        }
                        if let baseline = current.baseline { BaselineSummary(baseline: baseline) }
                        if current.measuredAt != nil {
                            Text("檢查時間 \(current.calculatedAt.formatted(date: .abbreviated, time: .shortened))")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        Text("供一般健康觀察。0–100 分數未啟用。").font(.footnote).foregroundStyle(.secondary)
                    }
                    if dashboard.paused || current.status == .noVisibleSamples || current.status == .sourceUnavailable ||
                        dashboard.storageFailed || current.status == .unavailable {
                        Button { tab = .settings } label: { Label("查看資料設定", systemImage: "gearshape") }
                            .buttonStyle(.bordered)
                    }
                    Panel {
                        Text("心率量測").font(.headline)
                        SampleLine("心率", sample: dashboard.paused ? nil : dashboard.heartRate)
                        Divider()
                        SampleLine("靜息心率", sample: dashboard.paused ? nil : dashboard.restingHeartRate)
                    }
                    Panel {
                        Text("今日 HRV 趨勢").font(.headline)
                        TrendChart(days: Array(dashboard.days.suffix(1)), compact: true)
                    }
                } else {
                    if model.busy { ProgressView("載入資料") }
                    else { Text("目前無法開啟本機資料。").foregroundStyle(.secondary) }
                }
            }
            .frame(maxWidth: 640)
            .padding()
            .frame(maxWidth: .infinity)
        }
        .refreshable { await model.refresh() }
        .toolbar {
            ToolbarItem {
                Button { Task { await model.refresh() } } label: {
                    Label("重新整理", systemImage: "arrow.clockwise")
                }
                .disabled(model.busy || model.dashboard?.paused == true)
            }
        }
    }

    private var trendPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                modeLabel
                if let dashboard = model.dashboard {
                    if dashboard.storageFailed { Label("目前無法存取本機資料", systemImage: "exclamationmark.circle") }
                    Panel {
                        Text("近七天 HRV").font(.headline)
                        TrendChart(days: dashboard.days, compact: false)
                    }
                    Panel {
                        Text("歷史觀察").font(.headline)
                        if dashboard.history.isEmpty {
                            Text("這段期間沒有已儲存的觀察。").foregroundStyle(.secondary)
                        } else {
                            LazyVStack(alignment: .leading, spacing: 12) {
                                ForEach(dashboard.history) { item in
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(item.measuredAt?.formatted(date: .abbreviated, time: .shortened) ?? "測量時間不可用")
                                            .font(.subheadline.weight(.semibold))
                                        Text(item.reason.explanation).font(.subheadline)
                                        if let value = item.value {
                                            Text("\(value.formatted(.number.precision(.fractionLength(0...1)))) ms")
                                                .font(.subheadline).foregroundStyle(.secondary)
                                        }
                                        DisclosureGroup("觀察依據") {
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text("計算時間 \(item.calculatedAt.formatted(date: .abbreviated, time: .shortened))")
                                                Text(item.specVersion)
                                                if let baseline = item.baseline {
                                                    BaselineSummary(baseline: baseline)
                                                }
                                            }.font(.footnote)
                                        }
                                    }
                                    Divider()
                                }
                            }
                        }
                    }
                } else {
                    if model.busy { ProgressView("載入資料") }
                    else { Text("目前無法開啟本機資料。") }
                }
            }
            .frame(maxWidth: 640).padding().frame(maxWidth: .infinity)
        }
        .refreshable { await model.refresh() }
    }

    @ViewBuilder private var modeLabel: some View {
        if model.mode == .synthetic {
            Label("示範模式・合成資料", systemImage: "testtube.2")
                .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
        }
    }
}

private struct Panel<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20))
    }
}

private struct MetricValue: View {
    let value: Double
    let unit: String
    let name: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name).font(.subheadline).foregroundStyle(.secondary)
            Text("\(value.formatted(.number.precision(.fractionLength(0...1)))) \(unit)")
                .font(.largeTitle.weight(.semibold)).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

private struct SampleLine: View {
    let title: LocalizedStringKey
    let sample: Sample?
    init(_ title: LocalizedStringKey, sample: Sample?) { self.title = title; self.sample = sample }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.subheadline.weight(.semibold))
            if let sample, let value = sample.value {
                Text("\(value.formatted(.number.precision(.fractionLength(0...1)))) \(sample.unit)")
                Text(sample.end.formatted(date: .abbreviated, time: .shortened))
                    .font(.footnote).foregroundStyle(.secondary)
            } else {
                Text("目前沒有可顯示的量測").font(.subheadline).foregroundStyle(.secondary)
            }
        }.accessibilityElement(children: .combine)
    }
}

private struct BaselineSummary: View {
    let baseline: Baseline
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("個人參考範圍").font(.subheadline.weight(.semibold))
            let low = baseline.lower.formatted(.number.precision(.fractionLength(0...1)))
            let high = baseline.upper.formatted(.number.precision(.fractionLength(0...1)))
            let center = baseline.median.formatted(.number.precision(.fractionLength(0...1)))
            Text("\(low)–\(high) ms · 中位數 \(center) ms")
            Text("\(baseline.dayCount) 個有效日 · \(baseline.evidence.count) 筆量測").foregroundStyle(.secondary)
        }.font(.subheadline).accessibilityElement(children: .combine)
    }
}

private struct TrendChart: View {
    let days: [TrendDay]
    let compact: Bool
    @ScaledMetric(relativeTo: .body) private var height = 165

    private struct Point: Identifiable {
        let id: String
        let date: Date
        let value: Double
        let series: String
    }

    private var points: [Point] {
        var profiles: [Profile?] = []
        return days.flatMap(\.samples).compactMap { item in
            guard let value = item.value else { return nil }
            if !profiles.contains(item.profile) { profiles.append(item.profile) }
            let index = profiles.firstIndex(of: item.profile) ?? 0
            return Point(id: item.id, date: item.end, value: value, series: String(localized: "量測分組 \(index + 1)"))
        }
    }

    var body: some View {
        let points = points
        if let first = days.first, let last = days.last, !points.isEmpty {
            Chart(points) { point in
                PointMark(x: .value("測量時間", point.date), y: .value("HRV（ms）", point.value))
                    .foregroundStyle(by: .value("量測分組", point.series))
                    .symbol(by: .value("量測分組", point.series))
            }
            .chartXScale(domain: first.date...last.end)
            .chartXAxis {
                if compact {
                    AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                        AxisGridLine()
                        AxisValueLabel(format: .dateTime.hour())
                    }
                } else {
                    AxisMarks(values: .stride(by: .day)) { _ in
                        AxisGridLine()
                        AxisValueLabel(format: .dateTime.month(.defaultDigits).day())
                    }
                }
            }
            .chartYAxisLabel("毫秒")
            .frame(height: height)
            .accessibilityHidden(true)
        } else {
            Text("此範圍目前沒有可顯示的 HRV 量測。").foregroundStyle(.secondary)
        }

        ForEach(days) { day in
            if day.samples.isEmpty {
                let date = day.date.formatted(.dateTime.month(.defaultDigits).day())
                Label(day.isOpen ? "今日尚無資料" : "\(date) 無資料", systemImage: "minus.circle")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        if let last = days.last, last.isOpen, !last.samples.isEmpty {
            Text("今日資料仍可能更新。").font(.footnote).foregroundStyle(.secondary)
        }
        if !points.isEmpty {
            DisclosureGroup("查看量測清單") {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(points) { point in
                        let time = point.date.formatted(date: .abbreviated, time: .shortened)
                        Text("\(time) · \(point.value.formatted(.number.precision(.fractionLength(0...1)))) ms · \(point.series)")
                    }
                }.font(.footnote)
            }
        }
    }
}

private struct SettingsView: View {
    @ObservedObject var model: AppModel
    @State private var confirmClear = false

    var body: some View {
        Form {
            Section("資料來源") {
                Button("使用合成示範資料") { Task { await model.select(.synthetic) } }
                    .disabled(model.busy || model.mode == .synthetic)
                if model.canUseAppleHealth {
                    Button("切換至 Apple 健康") { Task { await model.select(.appleHealth) } }
                        .disabled(model.busy || model.mode == .appleHealth)
                }
                if model.mode == .appleHealth {
                    Text("僅請求讀取 HRV、心率、靜息心率及心跳序列。")
                    Button("請求 Apple 健康讀取權限") { Task { await model.requestAccess() } }
                        .disabled(model.busy || model.dashboard?.paused == true)
                    if let message = model.accessMessage { Text(message).font(.footnote) }
                    Text("可在 Apple 健康管理資料存取。空結果可能來自量測、同步或讀取範圍。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Button("重新整理") { Task { await model.refresh() } }
                    .disabled(model.busy || model.dashboard?.paused == true)
            }
            Section("資料可用性") {
                ForEach(Metric.allCases, id: \.self) { metric in
                    let state = model.dashboard?.signals[metric]
                    VStack(alignment: .leading, spacing: 3) {
                        Text(metric.title).font(.subheadline.weight(.semibold))
                        Text(model.dashboard?.paused == true ? "已暫停讀取" : (state?.availability ?? .unknown).titleString)
                            .font(.subheadline).foregroundStyle(.secondary)
                        if metric == .heartbeatSeries, let evidence = state?.series,
                           state?.availability == .observed || state?.availability == .noChanges,
                           model.dashboard?.paused != true {
                            Text("心跳 \(evidence.beats) 筆 · 缺口 \(evidence.gapCount) · 最長連續 \(evidence.longestSegment.formatted(.number.precision(.fractionLength(0...1)))) 秒")
                                .font(.footnote)
                            if let seconds = evidence.observationDelay {
                                Text("從測量到本 App 首次讀取約 \(seconds.formatted(.number.precision(.fractionLength(0)))) 秒")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
                if let sync = model.dashboard?.lastSuccessfulSyncAt {
                    Text("上次成功讀取 \(sync.formatted(date: .abbreviated, time: .shortened))").font(.footnote)
                }
            }
            Section("個人基準") {
                if let baseline = model.dashboard?.current.baseline {
                    BaselineSummary(baseline: baseline)
                    Text("合成示範政策 \(baseline.version.split(separator: "/").prefix(2).joined(separator: "/"))")
                        .font(.footnote).foregroundStyle(.secondary)
                } else {
                    Text(model.mode == .synthetic ? "目前尚無可用基準。" : "Apple 健康的個人比較政策待驗證。可先查看合格 HRV 量測。")
                }
            }
            Section("本機資料與隱私") {
                Text("資料在本機處理。兩種來源分開儲存。清除本機紀錄後會暫停匯入。Apple 健康的來源資料由系統管理。")
                    .font(.subheadline)
                if model.dashboard?.storageFailed == true {
                    Label("本機儲存作業未完成", systemImage: "exclamationmark.circle")
                }
                if model.dashboard?.paused == true {
                    Button("恢復匯入") { Task { await model.setPaused(false) } }.disabled(model.busy)
                } else {
                    Button("暫停匯入") { Task { await model.setPaused(true) } }.disabled(model.busy)
                }
                Button("清除這個來源的本機紀錄", role: .destructive) { confirmClear = true }.disabled(model.busy)
            }
            Section("方法與限制") {
                Text("SDNN 描述心跳間隔變異。睡眠、活動、呼吸與量測條件都會影響它。App 提供一般健康資訊，0–100 分數維持關閉。")
                Text("參考：ESC／NASPE Task Force（1996）、Shaffer & Ginsberg（2017）、Kim 等人（2018）。")
                    .font(.footnote)
                Text("版本 \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.3.0")")
                    .font(.footnote)
            }
        }
        .confirmationDialog("清除這個來源的本機紀錄？", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("清除並暫停匯入", role: .destructive) { Task { await model.clear() } }
            Button("取消", role: .cancel) {}
        } message: {
            Text("這會清除 App 的本機量測、基準及同步進度。")
        }
    }
}

private extension Metric {
    var title: LocalizedStringKey {
        switch self {
        case .sdnn: "心率變異性 SDNN"
        case .heartRate: "心率 HR"
        case .restingHeartRate: "靜息心率 RHR"
        case .heartbeatSeries: "心跳序列"
        }
    }
}

private extension Availability {
    var titleString: String {
        switch self {
        case .unknown: String(localized: "尚未查詢")
        case .observed: String(localized: "已讀到資料")
        case .noVisibleSamples: String(localized: "目前沒有可讀資料")
        case .noChanges: String(localized: "這次沒有新變更")
        case .unavailable: String(localized: "查詢暫時未完成")
        case .sourceUnavailable: String(localized: "此裝置不支援")
        }
    }
}

private extension Status {
    var title: LocalizedStringKey {
        switch self {
        case .paused: "已暫停"
        case .sourceUnavailable: "來源不可用"
        case .unavailable: "暫時無法更新"
        case .noVisibleSamples: "目前沒有可讀資料"
        case .invalidData: "量測暫無法解讀"
        case .contextExcluded: "量測情境未符合比較條件"
        case .policyUnavailable: "可查看原始量測"
        case .stale: "上一筆量測已超過示範有效期"
        case .buildingBaseline: "參考資料準備中"
        case .ready: "可與個人參考比較"
        }
    }
}

private extension Reason {
    var explanation: LocalizedStringKey {
        switch self {
        case .paused: "可在設定恢復匯入。"
        case .sourceUnavailable: "目前裝置無法提供此類健康資料。"
        case .queryUnavailable: "查詢未完成。你仍可查看已儲存的歷史。"
        case .storageUnavailable: "無法完成本機儲存作業。請稍後重試。"
        case .noVisibleSamples: "可查看 Apple 健康的量測與讀取設定，或等待資料同步。"
        case .invalidData: "最近一筆未通過時間、單位或數值檢查。"
        case .contextUnknown: "量測情境未確認。可查看 HRV 數值與測量時間。"
        case .activeContext: "活動時的量測需要獨立條件。"
        case .unsupportedSource: "資料來源或量測方式尚無可比較的參考。"
        case .policyUnavailable: "這類量測的比較方法仍待核准。"
        case .stale: "可參考測量時間，等待下一筆可讀資料。"
        case .baselineInsufficient: "同條件的合格歷史量測仍不足。"
        case .baselineFlat: "目前的個人參考範圍過於集中。"
        case .belowReference: "這次 SDNN 低於同條件的個人參考帶。"
        case .withinReference: "這次 SDNN 位於同條件的個人參考帶。"
        case .aboveReference: "這次 SDNN 高於同條件的個人參考帶。"
        }
    }
}
