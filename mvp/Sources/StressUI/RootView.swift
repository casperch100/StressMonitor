import Charts
import Foundation
import SwiftUI
import StressApplication
import StressDomain
import StressInfrastructure
import StressPresentation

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
        await select(Self.launchMode)
    }

    /// TC-026-D. Debug builds only: the paired UI run relaunches the iPhone in Apple Health mode to
    /// exercise the P3-7 retraction through the same mode change a person makes in Settings.
    /// It reads no health data and requests no permission.
    private static var launchMode: Mode {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uiTestAppleHealthMode") { return .appleHealth }
        #endif
        return .synthetic
    }

    func select(_ mode: Mode) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        self.mode = mode
        dashboard = nil
        accessMessage = nil
        guard let service else { return }
        switch mode {
        case .synthetic: dashboard = await service.refresh()
        case .appleHealth: dashboard = await service.dashboard()
        }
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
    #if os(iOS)
    @StateObject private var watchDemo = WatchDemoConnection()

    private var watchDemoSummary: WatchDemoSummary? {
        guard model.mode == .synthetic, let dashboard = model.dashboard else { return nil }
        return WatchDemoSummary(dashboard)
    }
    #endif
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
        #if os(iOS)
        .onAppear { watchDemo.activate() }
        .onChange(of: watchDemoSummary, initial: true) { _, summary in
            if let summary { watchDemo.publish(summary) }
        }
        .onChange(of: model.mode) { _, mode in
            // P3-7. Leaving the synthetic demo withdraws the summary from the Watch.
            if mode != .synthetic { watchDemo.retract() }
        }
        #endif
        .onChange(of: scenePhase) { _, value in
            if value == .active, model.mode == .synthetic {
                Task { await model.refresh() }
            }
        }
    }

    private var today: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                DataSourceNote(mode: model.mode)
                #if os(iOS)
                if model.mode == .synthetic, let note = watchDemo.syncState.note {
                    Text(note).font(.footnote).foregroundStyle(.secondary)
                }
                #endif
                if let dashboard = model.dashboard {
                    let current = dashboard.current
                    Panel {
                        Text("最近一次量測").font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                        Label(current.summary, systemImage: current.summaryIcon)
                            .font(.title2.weight(.semibold))
                            .accessibilityAddTraits(.isHeader)
                        Text(current.reason.explanation)
                        if let measured = current.measuredAt {
                            Label("量測時間 \(measured.formatted(date: .abbreviated, time: .shortened))", systemImage: "clock")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        if current.value != nil || current.baseline != nil || current.measuredAt != nil {
                            DisclosureGroup("查看數字與比較依據") {
                                VStack(alignment: .leading, spacing: 10) {
                                    if let value = current.value {
                                        Text("心率變異性（HRV · SDNN）")
                                            .font(.subheadline).foregroundStyle(.secondary)
                                        Text("\(value.formatted(.number.precision(.fractionLength(0...1)))) 毫秒")
                                            .font(.title3.weight(.semibold)).monospacedDigit()
                                    }
                                    if let baseline = current.baseline { BaselineSummary(baseline: baseline) }
                                    if current.measuredAt != nil {
                                        Text("評估時間 \(current.calculatedAt.formatted(date: .abbreviated, time: .shortened))")
                                            .font(.footnote).foregroundStyle(.secondary)
                                    }
                                }
                                .padding(.top, 8)
                            }
                            .font(.subheadline)
                        }
                        Text("供日常健康觀察。0–100 分數尚未啟用。")
                            .font(.footnote).foregroundStyle(.secondary)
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
                        Text("今天的 HRV 變化").font(.headline)
                        TrendChart(days: Array(dashboard.days.suffix(1)), compact: true)
                        Button("查看近 7 天") { tab = .trends }
                            .font(.subheadline)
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
                DataSourceNote(mode: model.mode)
                if let dashboard = model.dashboard {
                    if dashboard.storageFailed { Label("目前無法存取本機資料", systemImage: "exclamationmark.circle") }
                    Panel {
                        Text("近 7 天的 HRV 變化").font(.headline)
                        Text("包含今天。沒有可用量測的日期會在圖表下方標示。")
                            .font(.subheadline).foregroundStyle(.secondary)
                        TrendChart(days: dashboard.days, compact: false)
                    }
                    Panel {
                        Text("量測紀錄").font(.headline)
                        if dashboard.history.isEmpty {
                            Text("這段期間還沒有量測紀錄。").foregroundStyle(.secondary)
                        } else {
                            LazyVStack(alignment: .leading, spacing: 12) {
                                ForEach(dashboard.history) { item in
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(item.summary).font(.subheadline.weight(.semibold))
                                        Text(item.measuredAt?.formatted(date: .abbreviated, time: .shortened) ?? "量測時間不可用")
                                            .font(.subheadline).foregroundStyle(.secondary)
                                        DisclosureGroup("查看量測細節") {
                                            VStack(alignment: .leading, spacing: 6) {
                                                Text(item.reason.explanation)
                                                if let value = item.value {
                                                    Text("HRV \(value.formatted(.number.precision(.fractionLength(0...1)))) 毫秒")
                                                }
                                                if let baseline = item.baseline { BaselineSummary(baseline: baseline) }
                                                Text("評估時間 \(item.calculatedAt.formatted(date: .abbreviated, time: .shortened))")
                                                Text("評估版本 \(item.specVersion)")
                                            }
                                            .font(.footnote)
                                            .padding(.top, 6)
                                        }
                                        .font(.subheadline)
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
}

private struct DataSourceNote: View {
    let mode: AppModel.Mode

    var body: some View {
        switch mode {
        case .synthetic:
            VStack(alignment: .leading, spacing: 4) {
                Label("示範資料", systemImage: "testtube.2")
                    .font(.subheadline.weight(.semibold))
                Text("畫面上的數字來自預先準備的範例。")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        case .appleHealth:
            Label("資料來源：Apple 健康", systemImage: "heart.text.clipboard")
                .font(.subheadline).foregroundStyle(.secondary)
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

private struct SampleLine: View {
    let title: LocalizedStringKey
    let sample: Sample?
    init(_ title: LocalizedStringKey, sample: Sample?) { self.title = title; self.sample = sample }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.subheadline.weight(.semibold))
            if let sample, let value = sample.value {
                Text("\(value.formatted(.number.precision(.fractionLength(0...1)))) 下／分鐘")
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
            Text("平常的參考範圍").font(.subheadline.weight(.semibold))
            let low = baseline.lower.formatted(.number.precision(.fractionLength(0...1)))
            let high = baseline.upper.formatted(.number.precision(.fractionLength(0...1)))
            let center = baseline.median.formatted(.number.precision(.fractionLength(0...1)))
            Text("\(low)–\(high) 毫秒，中位數 \(center) 毫秒")
            Text("取自 \(baseline.dayCount) 天共 \(baseline.evidence.count) 筆相似條件的量測")
                .foregroundStyle(.secondary)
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
            Text("每個點是一筆 HRV 量測，單位是毫秒。")
                .font(.subheadline).foregroundStyle(.secondary)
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
            .chartLegend(Set(points.map(\.series)).count > 1 ? .visible : .hidden)
            .chartYAxisLabel("毫秒")
            .frame(height: height)
            .accessibilityHidden(true)
        } else {
            Text("這段時間還沒有可顯示的量測。").foregroundStyle(.secondary)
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
                DataSourceNote(mode: model.mode)
                if model.mode == .appleHealth {
                    Button("切換至示範資料") { Task { await model.select(.synthetic) } }
                        .disabled(model.busy)
                } else if model.canUseAppleHealth {
                    Button("切換至 Apple 健康") { Task { await model.select(.appleHealth) } }
                        .disabled(model.busy)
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
            Section("有哪些資料可以看") {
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
            Section("平常的參考範圍") {
                Text("我們用過去相似條件下的量測，找出自己平常的範圍。")
                    .font(.subheadline).foregroundStyle(.secondary)
                if let baseline = model.dashboard?.current.baseline {
                    BaselineSummary(baseline: baseline)
                    DisclosureGroup("查看比較版本") {
                        Text(baseline.version).font(.footnote).foregroundStyle(.secondary)
                    }
                } else {
                    Text(model.mode == .synthetic ? "目前還沒有足夠的範例可以比較。" : "Apple 健康資料目前可用來查看量測。個人比較方法仍在驗證。")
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
            Section("怎麼看 HRV") {
                Text("每次心跳之間的時間會有變化。HRV（心率變異性）描述這些間隔的變化程度，呼吸、睡眠和活動都可能影響它。")
                Text("HRV 可用來觀察身體變化。判斷心理壓力或疾病需要其他資訊。0–100 分數尚未啟用。")
                    .font(.subheadline).foregroundStyle(.secondary)
                DisclosureGroup("量測方法與科學參考") {
                    Text("本 App 顯示的 HRV 採 SDNN，單位是毫秒。參考文獻包括 ESC／NASPE Task Force（1996）、Shaffer & Ginsberg（2017）及 Kim 等人（2018）。")
                        .font(.footnote)
                }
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
        case .sdnn: "心率變異性（HRV）"
        case .heartRate: "心率"
        case .restingHeartRate: "靜息心率"
        case .heartbeatSeries: "連續心跳紀錄"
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

private extension Assessment {
    var summary: LocalizedStringKey { AssessmentText.summary(status: status, direction: direction) }

    var summaryIcon: String {
        guard status == .ready else { return "info.circle" }
        switch direction {
        case .below: return "arrow.down.circle"
        case .within: return "equal.circle"
        case .above: return "arrow.up.circle"
        case nil: return "info.circle"
        }
    }
}

#if os(iOS)
private extension WatchDemoSyncState {
    // P3-9. Shown only when there is something to act on; an unpaired iPhone stays quiet.
    var note: LocalizedStringKey? {
        switch self {
        case .queued(let date): "已送出示範摘要給 Apple Watch · \(date.formatted(date: .omitted, time: .shortened))"
        case .failed: "無法送出示範摘要給 Apple Watch，下次更新時會重試。"
        case .idle, .unavailable: nil
        }
    }
}
#endif

private extension Reason {
    var explanation: LocalizedStringKey {
        switch self {
        case .paused: "可在設定恢復讀取。"
        case .sourceUnavailable: "目前裝置無法提供這項資料。可在設定查看來源。"
        case .queryUnavailable: "可以稍後重新整理，或先到趨勢查看已存的紀錄。"
        case .storageUnavailable: "手機上的資料暫時無法儲存。請稍後重試。"
        case .noVisibleSamples: "可在設定查看目前的資料來源，或稍後重新整理。"
        case .invalidData: "這筆資料的時間、單位或數字未通過檢查。請等下一筆量測。"
        case .contextUnknown: "目前不確定這筆是在什麼情況下量到的。可以先看數字與量測時間。"
        case .activeContext: "活動中的量測需要和類似活動條件下的紀錄比較。"
        case .unsupportedSource: "這個來源或量測方式還沒有可用的參考範圍。"
        case .policyUnavailable: "這類量測的比較方法仍在驗證。"
        case .stale: "請以顯示的量測時間為準，等下一筆資料更新。"
        case .baselineInsufficient: "需要累積更多相似條件下的量測，才能找出平常的範圍。"
        case .baselineFlat: "過去的量測數字太接近，目前無法建立有用的參考範圍。"
        case .belowReference: "這次的心跳間隔變化（HRV）低於相似條件下的平常範圍。"
        case .withinReference: "這次的心跳間隔變化（HRV）落在相似條件下的平常範圍內。"
        case .aboveReference: "這次的心跳間隔變化（HRV）高於相似條件下的平常範圍。"
        }
    }
}
