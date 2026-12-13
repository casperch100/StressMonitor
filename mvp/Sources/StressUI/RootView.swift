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
    @Published private(set) var feelings: [FeelingEntry] = []
    @Published private(set) var lastFeeling: FeelingEntry?
    @Published private(set) var feelingFailed = false
    /// BR-25. True while the just-saved (or reopened) entry shows its tags and the 完成 button.
    @Published private(set) var feelingEditing = false
    private let feelingLog: FeelingLog?
    private let demo: MVPService?
    private let live: MVPService?

    init() {
        let scenario = Self.launchScenario
        // BR-23 (ADR-012). People only ever see Apple Health. Synthetic data stays for Debug UI tests
        // and the macOS preview, which has no HealthKit.
        #if DEBUG || !os(iOS)
        demo = (try? LocalStore.appDirectory(for: "synthetic")).map {
            #if DEBUG
            // TC-019-G. UI tests start from an empty synthetic store; health data is never touched.
            if ProcessInfo.processInfo.arguments.contains("-uiTestResetDemo") { try? FileManager.default.removeItem(at: $0) }
            #endif
            return MVPService(provider: MockHealthDataProvider(scenario: scenario), store: LocalStore(directory: $0), policy: .synthetic)
        }
        #else
        demo = nil
        #endif
        // BR-25. Feelings live in their own protected directory on this iPhone, apart from HRV.
        feelingLog = (try? LocalStore.appDirectory(for: "feelings")).map {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-uiTestResetDemo") { try? FileManager.default.removeItem(at: $0) }
            #endif
            return FeelingLog(store: LocalFeelingStore(directory: $0))
        }
        #if os(iOS)
        live = (try? LocalStore.appDirectory(for: "healthkit")).map {
            #if DEBUG
            // TC-011-R. UI tests start the Apple Health mode from an empty local snapshot. HealthKit itself is untouched.
            if ProcessInfo.processInfo.arguments.contains("-uiTestResetAppleHealthStore") { try? FileManager.default.removeItem(at: $0) }
            #endif
            return MVPService(provider: HealthKitProvider(), store: LocalStore(directory: $0), policy: nil)
        }
        #else
        live = nil
        #endif
    }

    private var service: MVPService? { mode == .synthetic ? demo : live }
    var canUseAppleHealth: Bool { live != nil }

    func start() async {
        guard dashboard == nil else { return }
        await loadFeelings()
        await select(Self.launchMode)
    }

    // MARK: RQ-025, BR-25. Feelings

    func loadFeelings() async {
        guard let feelingLog else { return }
        do {
            feelings = try await feelingLog.entries()
            lastFeeling = feelings.last
            feelingFailed = false
        } catch { feelingFailed = true }
    }

    /// Tapping a level saves at once.
    func recordFeeling(_ level: Int) async {
        guard let feelingLog else { return }
        do {
            lastFeeling = try await feelingLog.record(level: level, at: Date())
            feelings = try await feelingLog.entries()
            feelingEditing = lastFeeling != nil
            feelingFailed = false
        } catch { feelingFailed = true }
    }

    /// BR-25. Within the cooldown a new number edits the same entry.
    func updateFeelingLevel(_ level: Int, for entry: FeelingEntry) async {
        guard let feelingLog else { return }
        do {
            try await feelingLog.updateLevel(level, for: entry.id)
            feelings = try await feelingLog.entries()
            lastFeeling = feelings.first { $0.id == entry.id }
        } catch { feelingFailed = true }
    }

    func editFeeling() { if lastFeeling != nil { feelingEditing = true } }
    func finishFeeling() { feelingEditing = false }

    func setTags(_ tags: Set<FeelingTag>, for entry: FeelingEntry) async {
        guard let feelingLog else { return }
        do {
            try await feelingLog.setTags(tags, for: entry.id)
            feelings = try await feelingLog.entries()
            lastFeeling = feelings.first { $0.id == entry.id }
        } catch { feelingFailed = true }
    }

    func deleteFeeling(_ entry: FeelingEntry) async {
        guard let feelingLog else { return }
        do {
            try await feelingLog.delete(entry.id)
            feelings = try await feelingLog.entries()
            if lastFeeling?.id == entry.id { lastFeeling = nil }
            feelingEditing = false
        } catch { feelingFailed = true }
    }

    /// TC-036–038. Debug builds only: `-uiTestScenario missing|stale|invalid|active|queryError`
    /// picks a synthetic scenario so UI tests can check the neutral empty and error states.
    private static var launchScenario: MockHealthDataProvider.Scenario {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-uiTestScenario"), index + 1 < arguments.count {
            switch arguments[index + 1] {
            case "missing": return .missing
            case "stale": return .stale
            case "invalid": return .invalid
            case "active": return .active
            case "queryError": return .queryError
            default: break
            }
        }
        #endif
        return .typical
    }

    /// TC-026-D. Debug builds only: the paired UI run relaunches the iPhone in Apple Health mode to
    /// exercise the P3-7 retraction through the same mode change a person makes in Settings.
    /// Entering the mode reads HealthKit like a person's switch would; on a simulator there are no samples.
    /// It never requests permission.
    private static var launchMode: Mode {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-uiTestAppleHealthMode") { return .appleHealth }
        if arguments.contains("-uiTestResetDemo") || arguments.contains("-uiTestScenario") { return .synthetic }
        #endif
        #if os(iOS)
        return .appleHealth
        #else
        return .synthetic
        #endif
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
        // M3. Foreground refresh is the normal path in both modes (IFD-05, technical architecture).
        case .appleHealth: dashboard = await service.refresh()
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
        // BR-25. Clearing local records removes feelings too.
        if let feelingLog {
            do { try await feelingLog.clear(); feelings = []; lastFeeling = nil; feelingEditing = false } catch { feelingFailed = true }
        }
    }
}

public struct StressRootView: View {
    @StateObject private var model = AppModel()
    #if os(iOS)
    @StateObject private var watchDemo = WatchDemoConnection()

    // ADR-011. Whatever the person sees on the iPhone, reduced to the Watch whitelist.
    private var watchDemoSummary: WatchDemoSummary? {
        guard let dashboard = model.dashboard else { return nil }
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
        // RQ-042, BR-27 (7). While the app is open, read again every 5 minutes; still never called "real time".
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(300))
                if scenePhase == .active { await model.refresh() }
            }
        }
        #if os(iOS)
        .onAppear { watchDemo.activate() }
        .onChange(of: watchDemoSummary, initial: true) { _, summary in
            // ADR-011, P3-7. Paused, cleared or nothing to show: the Watch drops what it had.
            if let summary { watchDemo.publish(summary) } else if model.dashboard != nil { watchDemo.retract() }
        }
        #endif
        .onChange(of: scenePhase) { _, value in
            if value == .active {
                Task { await model.refresh() }
            }
        }
    }

    private var sourceLine: some View {
        SourceLine(mode: model.mode, syncNote: syncNote, lastRead: model.dashboard?.lastSuccessfulSyncAt)
    }

    private var syncNote: String? {
        #if os(iOS)
        watchDemo.syncState.note
        #else
        nil
        #endif
    }

    private var today: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                sourceLine
                if let dashboard = model.dashboard {
                    let current = dashboard.current
                    let gauge = RangeGaugeModel(current)
                    let leads = AssessmentText.leadsWithValue(status: current.status, value: current.value)
                    let heartNow = dashboard.paused ? nil : dashboard.heartRate?.value
                    if !dashboard.paused, current.value != nil || heartNow != nil {
                        // RQ-042, ADR-014. Two numbers first, like a glance at the watch; the status sits under them.
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .firstTextBaseline, spacing: 28) { headlineNumbers(hrv: current.value, heart: heartNow) }
                            VStack(alignment: .leading, spacing: 12) { headlineNumbers(hrv: current.value, heart: heartNow) }
                        }
                        .padding(.top, 36)
                        VStack(alignment: .leading, spacing: 4) {
                            // AC-010. Not comparable yet: a quiet note, never "not compared" as a headline.
                            Text(leads ? AssessmentText.notComparedNote : current.summary)
                                .font(.headline)
                            if let measured = current.measuredAt {
                                Text("最近一次量測 \(DisplayTime.text(measured, now: Date()))")
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .padding(.top, 10)
                    } else {
                    // BR-18. One idea per screen: where today sits against your own usual range.
                    Text(current.summary)
                        .font(.largeTitle.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, 40)
                    if let measured = current.measuredAt {
                        Text("量測時間 \(DisplayTime.text(measured, now: Date()))")
                            .font(.subheadline).foregroundStyle(.secondary).padding(.top, 16)
                    }
                    }
                    if !leads, gauge.isVisible {
                        RangeGauge(model: gauge).padding(.top, 24)
                        GuideLink(.gauge).padding(.top, 6)
                    }
                    // BR-09. Every assessment keeps one understandable reason.
                    Text(current.reason.explanation)
                        .font(.subheadline).foregroundStyle(.secondary).padding(.top, 16)
                    // RQ-040. Teaches how to read the numbers on this page; never judges them.
                    GuideLink(nil).padding(.top, 10)
                    // RQ-042, BR-27. Today from 0 to 24 h: heart-rate line above, HRV points below.
                    if !dashboard.paused { TodayDayChart(data: dashboard.dayChart).padding(.top, 28) }
                    // RQ-025. The core daily action: say how stressed you feel right now.
                    FeelingCard(model: model).padding(.top, 28)
                    if current.baseline != nil || (!gauge.isVisible && current.value != nil && !leads) {
                        DisclosureGroup("查看比較依據") {
                            VStack(alignment: .leading, spacing: 10) {
                                if !gauge.isVisible, let value = current.value {
                                    Text("心率變異性（HRV · SDNN）")
                                        .font(.subheadline).foregroundStyle(.secondary)
                                    Text("\(value.formatted(.number.precision(.fractionLength(0...1)))) 毫秒")
                                        .font(.title3.weight(.semibold)).monospacedDigit()
                                }
                                if let baseline = current.baseline { BaselineSummary(baseline: baseline) }
                                if current.measuredAt != nil {
                                    Text("評估時間 \(DisplayTime.text(current.calculatedAt, now: Date()))")
                                        .font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                            .padding(.top, 8)
                        }
                        .font(.subheadline)
                        .padding(.top, 12)
                    }
                    // BR-23. With nothing read yet, the one thing to do is allow read access.
                    if model.mode == .appleHealth, !dashboard.paused,
                       dashboard.lastSuccessfulSyncAt == nil || current.status == .noVisibleSamples || current.status == .sourceUnavailable {
                        Button { Task { await model.requestAccess() } } label: {
                            Label("允許讀取 Apple 健康", systemImage: "heart.text.clipboard")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(model.busy)
                        .padding(.top, 16)
                        if let message = model.accessMessage { Text(message).font(.footnote).foregroundStyle(.secondary).padding(.top, 6) }
                    }
                    if dashboard.paused || current.status == .noVisibleSamples || current.status == .sourceUnavailable ||
                        dashboard.storageFailed || current.status == .unavailable {
                        Button { tab = .settings } label: { Label("查看資料設定", systemImage: "gearshape") }
                            .buttonStyle(.bordered).padding(.top, 16)
                    }
                    Divider().padding(.top, 36)
                    HStack(alignment: .top, spacing: 16) {
                        SampleLine("心率", sample: dashboard.paused ? nil : dashboard.heartRate)
                            .padding(.trailing, 30)
                            .overlay(alignment: .topTrailing) { GuideButton(.heartRate) }
                        SampleLine("靜息心率", sample: dashboard.paused ? nil : dashboard.restingHeartRate)
                            .padding(.trailing, 30)
                            .overlay(alignment: .topTrailing) { GuideButton(.restingHeartRate) }
                    }
                    .padding(.top, 20)
                    // BR-21. Respiration and blood oxygen: a value, a unit and a time, never a judgement.
                    if !dashboard.paused {
                        HStack(alignment: .top, spacing: 16) {
                            VitalLine("呼吸率", kind: .respiratoryRate, sample: dashboard.respiratoryRate)
                                .padding(.trailing, 30)
                                .overlay(alignment: .topTrailing) { GuideButton(.respiratoryRate) }
                            VitalLine("血氧飽和度", kind: .oxygenSaturation, sample: dashboard.oxygenSaturation)
                                .padding(.trailing, 30)
                                .overlay(alignment: .topTrailing) { GuideButton(.oxygenSaturation) }
                        }
                        .padding(.top, 20)
                        HStack(alignment: .top, spacing: 16) {
                            stepsRow(dashboard.steps)
                                .padding(.trailing, 30)
                                .overlay(alignment: .topTrailing) { GuideButton(.steps) }
                            // RQ-041, BR-26. Last night: a duration and a span, nothing judged.
                            sleepRow(dashboard.sleep)
                                .padding(.trailing, 30)
                                .overlay(alignment: .topTrailing) { GuideButton(.sleep) }
                        }
                        .padding(.top, 20)
                    }
                    Button("查看近 7 天") { tab = .trends }
                        .font(.body).padding(.top, 32)
                } else {
                    if model.busy { ProgressView("載入資料").padding(.top, 40) }
                    else { Text("目前無法開啟本機資料。").foregroundStyle(.secondary).padding(.top, 40) }
                }
            }
            .frame(maxWidth: 640, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity)
        }
        .background(Paper())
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

    /// RQ-042. HRV and heart rate side by side; a missing one says 暫無資料.
    @ViewBuilder
    private func headlineNumbers(hrv: Double?, heart: Double?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text("HRV").font(.footnote).foregroundStyle(.secondary)
                GuideButton(.hrv)
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(hrv.map { $0.formatted(.number.precision(.fractionLength(0...1))) } ?? String(localized: "暫無資料"))
                    .font(hrv == nil ? .title3 : .system(.largeTitle, weight: .semibold)).monospacedDigit()
                if hrv != nil { Text("毫秒").font(.title3).foregroundStyle(.secondary) }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("todayValueHeadline")
        }
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text("心率").font(.footnote).foregroundStyle(.secondary)
                GuideButton(.heartRate)
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(heart.map { $0.formatted(.number.precision(.fractionLength(0))) } ?? String(localized: "暫無資料"))
                    .font(heart == nil ? .title3 : .system(.largeTitle, weight: .semibold)).monospacedDigit()
                if heart != nil { Text("下／分").font(.title3).foregroundStyle(.secondary) }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("todayHeartHeadline")
        }
    }

    /// BR-20. A count and a time, or a neutral line; never a goal, progress or a zero for "no data".
    private func stepsRow(_ reading: StepsReading) -> some View {
        var count: Int?
        var asOf: Date?
        if case .count(let value, let at) = reading { count = value; asOf = at }
        let text = StepsDisplay.text(count: count, asOf: asOf, now: Date())
        return VStack(alignment: .leading, spacing: 4) {
            Text("今日步數").font(.footnote).foregroundStyle(.secondary)
            Text(text.value).font(count == nil ? .subheadline : .title3).monospacedDigit()
                .foregroundStyle(count == nil ? Color.secondary : Color.primary)
            if let detail = text.detail { Text(detail).font(.footnote).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("todaySteps")
    }

    /// BR-26. "6 小時 30 分" and "23:50 – 06:30", or 暫無資料.
    private func sleepRow(_ reading: SleepReading) -> some View {
        var night: SleepNight?
        if case .night(let value) = reading { night = value }
        let text = SleepDisplay.text(night, now: Date())
        return VStack(alignment: .leading, spacing: 4) {
            Text("昨晚睡眠").font(.footnote).foregroundStyle(.secondary)
            Text(text.value).font(night == nil ? .subheadline : .title3).monospacedDigit()
                .foregroundStyle(night == nil ? Color.secondary : Color.primary)
            if let detail = text.detail { Text(detail).font(.footnote).monospacedDigit().foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("todaySleep")
    }

    private var trendPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                SourceLine(mode: model.mode, syncNote: nil, lastRead: model.dashboard?.lastSuccessfulSyncAt)
                if let dashboard = model.dashboard {
                    let gauge = RangeGaugeModel(dashboard.current)
                    let band = gauge.hasBand ? gauge.lower.flatMap { lower in gauge.upper.map { (lower: lower, upper: $0, median: gauge.median) } } : nil
                    if dashboard.storageFailed { Label("目前無法存取本機資料", systemImage: "exclamationmark.circle").padding(.top, 16) }
                    Text("近 7 天").font(.largeTitle.weight(.semibold)).padding(.top, 32)
                        .accessibilityAddTraits(.isHeader)
                    Text(band == nil ? "每個點是一筆 HRV 量測，單位是毫秒。" : "每個點是一筆量測，淡色帶是你平常的範圍。")
                        .font(.subheadline).foregroundStyle(.secondary).padding(.top, 8)
                    TrendChart(days: dashboard.days, band: band, feelings: model.feelings).padding(.top, 24)
                    // 2026-12-13 (owner). Only the 7-day chart; assessments stay in the local snapshot (AC-013).
                } else {
                    if model.busy { ProgressView("載入資料").padding(.top, 40) }
                    else { Text("目前無法開啟本機資料。").padding(.top, 40) }
                }
            }
            .frame(maxWidth: 640, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity)
        }
        .background(Paper())
        .refreshable { await model.refresh() }
    }
}

/// Today and Trends: one quiet line that keeps the data source and the Watch hand-off visible (BR-14, BR-16).
private struct SourceLine: View {
    let mode: AppModel.Mode
    let syncNote: String?
    let lastRead: Date?

    var body: some View {
        switch mode {
        case .synthetic:
            Text(syncNote.map { "示範資料 · \($0)" } ?? "示範資料")
                .font(.footnote).foregroundStyle(.secondary)
                .accessibilityIdentifier("sourceLine")
        case .appleHealth:
            // BR-11 (M3). A snapshot is never presented as just updated: say when it was last read.
            Text(SourceText.appleHealth(lastRead: lastRead, now: Date()) + (syncNote.map { " · " + $0 } ?? ""))
                .font(.footnote).foregroundStyle(.secondary)
                .accessibilityIdentifier("sourceLine")
        }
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

/// RQ-042, BR-27 (ADR-014). Two lanes on one 0–24 h axis: heart rate as a light line broken at gaps,
/// HRV as points never joined. A dashed line marks now; the rest of the day is empty.
private struct TodayDayChart: View {
    let data: DayChartData
    @Environment(\.colorScheme) private var scheme
    private var palette: Palette { scheme == .dark ? .dark : .light }

    var body: some View {
        let start = Calendar.current.startOfDay(for: Date())
        let end = start.addingTimeInterval(86_400)
        let now = Date()
        let ticks = stride(from: 0, through: 24, by: 6).map { start.addingTimeInterval(Double($0) * 3_600) }
        VStack(alignment: .leading, spacing: 8) {
            Text("今天 0–24 時").font(.headline).accessibilityAddTraits(.isHeader)
            if data.heart.isEmpty && data.hrv.isEmpty {
                Text("今天還沒有量測。").font(.subheadline).foregroundStyle(.secondary)
            } else {
                Text("心率（下／分）").font(.caption).foregroundStyle(.secondary)
                Chart {
                    ForEach(data.heart) { point in
                        LineMark(x: .value("時間", point.time), y: .value("心率", point.value), series: .value("段", point.segment))
                            .foregroundStyle(palette.secondary.opacity(0.6))
                            .lineStyle(StrokeStyle(lineWidth: 1.5))
                    }
                    RuleMark(x: .value("現在", now)).foregroundStyle(palette.ink.opacity(0.45)).lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
                .chartXScale(domain: start...end)
                .chartYScale(domain: range(data.heart, pad: 8))
                .chartXAxis(.hidden)
                .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) { value in axisLabel(value) } }
                .frame(height: 110)
                Text("HRV（毫秒，每一點是一筆量測）").font(.caption).foregroundStyle(.secondary)
                Chart {
                    ForEach(data.hrv) { point in
                        PointMark(x: .value("時間", point.time), y: .value("HRV", point.value))
                            .foregroundStyle(palette.accent).symbolSize(60)
                    }
                    RuleMark(x: .value("現在", now)).foregroundStyle(palette.ink.opacity(0.45)).lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
                .chartXScale(domain: start...end)
                .chartXAxis {
                    AxisMarks(values: ticks) { value in
                        AxisGridLine()
                        AxisValueLabel { Text("\(Int(((value.as(Date.self) ?? start).timeIntervalSince(start) / 3_600).rounded()))") }
                    }
                }
                .chartYScale(domain: range(data.hrv, pad: 6))
                .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) { value in axisLabel(value) } }
                .frame(height: 100)
                Text("手錶沒量到的時段會斷開，不連線；現在之後是空的。").font(.caption).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(summary)
        .accessibilityIdentifier("todayChart")
    }

    /// Both lanes use the same label width so their time axes, and the "now" lines, line up.
    private func axisLabel(_ value: AxisValue) -> some AxisMark {
        AxisValueLabel {
            Text(value.as(Double.self).map { $0.formatted(.number.precision(.fractionLength(0))) } ?? "")
                .frame(width: 30, alignment: .trailing)
        }
    }

    /// The values' own range with a little room, so a line is not squashed against zero.
    private func range(_ points: [DayPoint], pad: Double) -> ClosedRange<Double> {
        guard let low = points.map(\.value).min(), let high = points.map(\.value).max() else { return 0...1 }
        return max(0, low - pad)...(high + pad)
    }

    private var summary: String {
        var parts = [String(localized: "今天 0 到 24 時")]
        if let low = data.heart.map(\.value).min(), let high = data.heart.map(\.value).max() {
            parts.append(String(localized: "心率介於 \(Int(low.rounded())) 到 \(Int(high.rounded())) 下／分"))
        }
        if !data.hrv.isEmpty {
            parts.append(String(localized: "HRV 共 \(data.hrv.count) 筆"))
        }
        if data.heart.isEmpty && data.hrv.isEmpty { parts.append(String(localized: "還沒有量測")) }
        return parts.joined(separator: "，")
    }
}

/// RQ-025, BR-25 (ADR-010, revised 2026-12-13). A tap saves with clear feedback; tags are optional; 完成 folds the
/// card into one confirming line. For three minutes there is no new entry, only 修改 of the same one.
private struct FeelingCard: View {
    @ObservedObject var model: AppModel
    /// 2026-12-13. Folded by default: the app does not keep asking how you feel.
    @State private var open = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 5)) { context in
            VStack(alignment: .leading, spacing: 10) {
                let latest = model.feelings.last
                if model.feelingEditing, let entry = model.lastFeeling {
                    Text("記錄現在的感受").font(.headline).accessibilityAddTraits(.isHeader)
                    editor(entry, now: context.date)
                } else if let latest, FeelingCooldown.isActive(latest: latest.recordedAt, now: context.date) {
                    Text("記錄現在的感受").font(.headline).accessibilityAddTraits(.isHeader)
                    collapsed(latest, now: context.date)
                } else if open {
                    HStack {
                        Text("記錄現在的感受").font(.headline).accessibilityAddTraits(.isHeader)
                        Spacer()
                        Button("收起") { open = false }.font(.subheadline)
                    }
                    levels(selected: nil) { level in
                        open = false
                        Task { await model.recordFeeling(level) }
                    }
                    ends
                } else {
                    Button { open = true } label: {
                        Label("記錄現在的感受", systemImage: "plus.circle").font(.headline)
                    }
                    .accessibilityIdentifier("feeling.open")
                }
                if model.feelingFailed {
                    Text("剛剛沒存成功，請再點一次。").font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .sensoryFeedback(.success, trigger: model.lastFeeling?.id)
        .onDisappear { model.finishFeeling(); open = false }
    }

    private func levels(selected: Int?, tap: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 10) {
            ForEach(Array(FeelingEntry.levels), id: \.self) { level in
                let on = level == selected
                Button { tap(level) } label: {
                    Text("\(level)").font(.title3.weight(.semibold)).monospacedDigit()
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.bordered)
                .tint(on ? Color.accentColor : nil)
                .overlay { if on { Capsule().stroke(Color.accentColor, lineWidth: 2) } }
                .accessibilityLabel("感受 \(level)")
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("feeling.level.\(level)")
            }
        }
    }

    private var ends: some View {
        HStack {
            Text("1 " + FeelingText.lowEnd)
            Spacer()
            Text("5 " + FeelingText.highEnd)
        }
        .font(.caption).foregroundStyle(.secondary)
    }

    @ViewBuilder
    private func editor(_ entry: FeelingEntry, now: Date) -> some View {
        Label("已記下 " + FeelingText.entry(entry, now: now), systemImage: "checkmark.circle.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.accentColor)
            .accessibilityIdentifier("feeling.saved")
        Text("要改數字的話，直接點：").font(.footnote).foregroundStyle(.secondary)
        levels(selected: entry.level) { level in Task { await model.updateFeelingLevel(level, for: entry) } }
        ends
        Text("想多記一點的話（可不選）").font(.footnote).foregroundStyle(.secondary).padding(.top, 4)
        ForEach(FeelingTag.Group.allCases, id: \.self) { group in
            HStack(spacing: 8) {
                Text(FeelingText.title(group)).font(.caption).foregroundStyle(.secondary).frame(width: 34, alignment: .leading)
                ForEach(FeelingTag.allCases.filter { $0.group == group }, id: \.self) { tag in
                    let on = entry.tags.contains(tag)
                    Button {
                        var tags = entry.tags
                        if on { tags.remove(tag) } else { tags.insert(tag) }
                        Task { await model.setTags(tags, for: entry) }
                    } label: {
                        Text(FeelingText.title(tag)).font(.caption)
                    }
                    .buttonStyle(.bordered)
                    .tint(on ? Color.accentColor : Color.secondary)
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityIdentifier("feeling.tag.\(tag.rawValue)")
                }
            }
        }
        HStack {
            Button("刪除這筆", role: .destructive) { Task { await model.deleteFeeling(entry) } }
                .font(.footnote)
            Spacer()
            Button("完成") { model.finishFeeling() }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("feeling.done")
        }
        .padding(.top, 4)
    }

    @ViewBuilder
    private func collapsed(_ entry: FeelingEntry, now: Date) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor)
            Text(FeelingText.summary(entry, now: now))
                .font(.subheadline)
                .accessibilityIdentifier("feeling.collapsed")
            Spacer()
            Button("修改") { model.editFeeling() }
                .font(.subheadline)
                .accessibilityIdentifier("feeling.edit")
        }
        Text("3 分鐘後可以再記一筆。").font(.caption).foregroundStyle(.secondary)
    }
}

/// RQ-040, BR-22, docs/31. A small info button that opens one topic of the reading guide.
private struct GuideButton: View {
    let topic: ReadingGuide.Topic
    @State private var open = false
    init(_ topic: ReadingGuide.Topic) { self.topic = topic }

    var body: some View {
        Button { open = true } label: {
            Image(systemName: "info.circle").font(.footnote).frame(minWidth: 28, minHeight: 28)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .accessibilityLabel("說明：\(ReadingGuide.entry(topic).title)")
        .accessibilityIdentifier("guide.\(topic.rawValue)")
        // Centre the 28 pt tap target on the footnote label line beside it.
        .alignmentGuide(.top) { $0[.top] + 6 }
        .sheet(isPresented: $open) { ReadingGuideSheet(topics: [topic]) }
    }
}

/// A text link: one topic, or the whole guide when `topic` is nil.
private struct GuideLink: View {
    let topic: ReadingGuide.Topic?
    @State private var open = false
    init(_ topic: ReadingGuide.Topic?) { self.topic = topic }

    var body: some View {
        Button { open = true } label: {
            Label(topic.map { ReadingGuide.entry($0).title } ?? "怎麼讀這些數字", systemImage: "info.circle")
                .font(.subheadline)
        }
        .accessibilityIdentifier("guideLink.\(topic?.rawValue ?? "all")")
        .sheet(isPresented: $open) { ReadingGuideSheet(topics: topic.map { [$0] } ?? ReadingGuide.Topic.allCases) }
    }
}

private struct ReadingGuideSheet: View {
    let topics: [ReadingGuide.Topic]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    ForEach(topics) { topic in GuideEntryView(entry: ReadingGuide.entry(topic)) }
                    Text(ReadingGuide.reminder).font(.footnote).foregroundStyle(.secondary)
                    let used = ReadingGuide.sources.filter { source in topics.contains { ReadingGuide.entry($0).sources.contains(source) } }
                    if !used.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("來源").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                            ForEach(used) { source in
                                Text("[\(source.id)] \(source.title)").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .frame(maxWidth: 640, alignment: .leading)
                .padding(24)
            }
            .background(Paper())
            .navigationTitle(topics.count == 1 ? ReadingGuide.entry(topics[0]).title : "怎麼讀這些數字")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
        .accessibilityIdentifier("guideSheet")
    }
}

private struct GuideEntryView: View {
    let entry: ReadingGuide.Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(entry.title).font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
            section("這是什麼", entry.whatItIs)
            section("怎麼看", entry.howToRead)
            if let influences = entry.influences { section("可能影響它的事", influences) }
            if !entry.sources.isEmpty {
                Text("來源 " + entry.sources.map { "[\($0.id)]" }.joined(separator: " "))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func section(_ title: LocalizedStringKey, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            Text(text).font(.body).fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct SampleLine: View {
    let title: LocalizedStringKey
    let sample: Sample?
    init(_ title: LocalizedStringKey, sample: Sample?) { self.title = title; self.sample = sample }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.footnote).foregroundStyle(.secondary)
            if let sample, let value = sample.value {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value.formatted(.number.precision(.fractionLength(0...1)))).font(.title3).monospacedDigit()
                    Text("下／分").font(.footnote).foregroundStyle(.secondary)
                }
                Text(DisplayTime.text(sample.end, now: Date())).font(.footnote).foregroundStyle(.secondary)
            } else {
                Text("暫無資料").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// BR-21. Same shape as the heart rate line, without colour, icon or label of any kind beyond the value.
private struct VitalLine: View {
    let title: LocalizedStringKey
    let kind: VitalsDisplay.Kind
    let sample: Sample?
    init(_ title: LocalizedStringKey, kind: VitalsDisplay.Kind, sample: Sample?) {
        self.title = title
        self.kind = kind
        self.sample = sample
    }

    var body: some View {
        let text = VitalsDisplay.text(kind, value: sample?.value, at: sample?.end, now: Date())
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.footnote).foregroundStyle(.secondary)
            if sample != nil {
                Text(text.value).font(.title3).monospacedDigit()
                if let detail = text.detail { Text(detail).font(.footnote).foregroundStyle(.secondary) }
            } else {
                Text(text.value).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(kind == .respiratoryRate ? "todayRespiration" : "todayOxygen")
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
    let band: (lower: Double, upper: Double, median: Double?)?
    var feelings: [FeelingEntry] = []
    @Environment(\.colorScheme) private var scheme
    @ScaledMetric(relativeTo: .body) private var height = 220

    private var palette: Palette { scheme == .dark ? .dark : .light }

    private struct Point: Identifiable {
        let id: String
        let date: Date
        let value: Double
        let series: String
        let isOpenDay: Bool
    }

    private var points: [Point] {
        var profiles: [Profile?] = []
        return days.flatMap { day in
            day.samples.compactMap { item -> Point? in
                guard let value = item.value else { return nil }
                if !profiles.contains(item.profile) { profiles.append(item.profile) }
                let index = profiles.firstIndex(of: item.profile) ?? 0
                return Point(id: item.id, date: item.end, value: value,
                             series: String(localized: "量測分組 \(index + 1)"), isOpenDay: day.isOpen)
            }
        }
    }

    /// BR-12, AC-019. The chart's text equivalent, now that the record list is gone.
    private func chartSummary(_ points: [Point]) -> String {
        guard let low = points.map(\.value).min(), let high = points.map(\.value).max() else { return String(localized: "近 7 天沒有 HRV 量測") }
        let format = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...1))
        return String(localized: "近 7 天共 \(points.count) 筆 HRV 量測，介於 \(low.formatted(format)) 到 \(high.formatted(format)) 毫秒")
    }

    private func yDomain(_ points: [Point]) -> ClosedRange<Double> {
        let values = points.map(\.value) + (band.map { [$0.lower, $0.upper] } ?? [])
        guard let low = values.min(), let high = values.max() else { return 0...1 }
        return (low - 5)...(high + 5)
    }

    var body: some View {
        let points = points
        if let first = days.first, let last = days.last, !points.isEmpty {
            // BR-12, BR-19. Every measurement is a point, never joined; today's open day is hollow.
            Chart {
                if let band {
                    RectangleMark(xStart: .value("起", first.date), xEnd: .value("迄", last.end),
                                  yStart: .value("平常下限", band.lower), yEnd: .value("平常上限", band.upper))
                        .foregroundStyle(palette.band)
                    if let median = band.median {
                        RuleMark(y: .value("中位數", median))
                            .lineStyle(StrokeStyle(lineWidth: 0.75, dash: [2, 3]))
                            .foregroundStyle(palette.secondary.opacity(0.6))
                    }
                }
                ForEach(points) { point in
                    if point.isOpenDay {
                        PointMark(x: .value("測量時間", point.date), y: .value("HRV（ms）", point.value))
                            .symbol(.circle.strokeBorder(lineWidth: 1.5))
                            .foregroundStyle(palette.ink)
                    } else {
                        PointMark(x: .value("測量時間", point.date), y: .value("HRV（ms）", point.value))
                            .foregroundStyle(palette.ink)
                            .symbol(by: .value("量測分組", point.series))
                    }
                }
            }
            .chartXScale(domain: first.date...last.end)
            .chartYScale(domain: yDomain(points))
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisValueLabel(format: .dateTime.month(.defaultDigits).day())
                }
            }
            .chartYAxis {
                if let band {
                    AxisMarks(values: [band.lower, band.upper]) { _ in AxisValueLabel() }
                } else {
                    AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                        AxisGridLine()
                        AxisValueLabel()
                    }
                }
            }
            .chartLegend(Set(points.map(\.series)).count > 1 ? .visible : .hidden)
            .chartYAxisLabel("毫秒")
            .frame(height: height)
            .accessibilityElement()
            .accessibilityLabel(chartSummary(points))
            .accessibilityIdentifier("trendChart")
        } else {
            Text("這段時間還沒有可顯示的量測。").foregroundStyle(.secondary)
        }

        // RQ-025, BR-25. Feelings on their own lane under the HRV points: same days, not joined, no colour meaning.
        if let first = days.first, let last = days.last {
            let shown = feelings.filter { $0.recordedAt >= first.date && $0.recordedAt <= last.end }
            if !shown.isEmpty {
                Text("你記下的感受（1 很輕鬆 · 5 壓力很大）").font(.footnote).foregroundStyle(.secondary).padding(.top, 16)
                Chart(shown) { entry in
                    PointMark(x: .value("記錄時間", entry.recordedAt), y: .value("感受", entry.level))
                        .symbol(.square)
                        .foregroundStyle(palette.ink)
                        .annotation(position: .top, spacing: 2) {
                            Text("\(entry.level)").font(.caption2).foregroundStyle(palette.secondary)
                        }
                }
                .chartXScale(domain: first.date...last.end)
                .chartYScale(domain: 0.5...5.5)
                .chartYAxis { AxisMarks(values: [1, 5]) { _ in AxisValueLabel() } }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) { _ in
                        AxisValueLabel(format: .dateTime.month(.defaultDigits).day())
                    }
                }
                .frame(height: 90)
                .accessibilityElement()
                .accessibilityLabel(shown.map { FeelingText.entry($0, now: Date()) }.joined(separator: "，"))
                .accessibilityIdentifier("feelingLane")
            }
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

    }
}

#if DEBUG && os(iOS)
/// ADR-009 plan D, docs/30. Debug builds only. Counts are computed on this device from the existing read access,
/// kept in memory while this screen is open, and never saved, exported or logged.
private struct SDNNEvidenceSection: View {
    @State private var running = false
    @State private var summary: SDNNContextEvidenceSummary?
    @State private var failed = false
    private let days = 28

    var body: some View {
        Section("SDNN 情境取證（僅 Debug）") {
            Text("只在這台裝置上計算近 \(days) 天的筆數，不會保存、匯出或傳出。這些是衍生健康資料，請不要截圖或貼到任何地方，只要告訴我結論類別。")
                .font(.footnote).foregroundStyle(.secondary)
            Button(running ? "計算中…" : "計算近 \(days) 天統計") { Task { await run() } }
                .disabled(running)
            if failed { Text("目前無法讀取，請確認已授權。").font(.footnote) }
            if let summary { SDNNEvidenceRows(summary: summary) }
        }
    }

    private func run() async {
        running = true
        failed = false
        let outcome = await SDNNEvidenceReader().summarize(days: days, asOf: Date(), calendar: .current)
        switch outcome {
        case .counted(let result): summary = result
        case .unavailable, .failed: summary = nil; failed = true
        }
        running = false
    }
}

private struct SDNNEvidenceRows: View {
    let summary: SDNNContextEvidenceSummary

    var body: some View {
        Group {
            row("SDNN 筆數", summary.total)
            if summary.total == 0 {
                Text("沒有 SDNN 樣本：可能尚未授權、這段期間沒有量測，或 Watch 尚未同步。").font(.footnote)
            } else {
                row("量測前 5 分鐘到量測結束之間有心率樣本", summary.withHeartSample, of: summary.total)
                row("沒有心率樣本", summary.noHeartSample, of: summary.total)
                row("心率樣本全是靜止", summary.sedentaryOnly, of: summary.total)
                row("含活動中的心率樣本", summary.anyActive, of: summary.total)
                row("心率樣本全沒有情境", summary.notSetOnly, of: summary.total)
                row("靜止加沒有情境（無活動中）", summary.sedentaryAndNotSet, of: summary.total)
                Text("時段 00–05：\(block(0)) · 06–11：\(block(6)) · 12–17：\(block(12)) · 18–23：\(block(18))")
                    .font(.footnote)
                let days = summary.byDay.values
                Text("有 SDNN 的天數 \(days.count) · 單日最少 \(days.min() ?? 0)、最多 \(days.max() ?? 0) 筆")
                    .font(.footnote)
                ForEach(summary.byOSVersion.sorted { $0.key < $1.key }, id: \.key) { Text("系統 \($0.key)：\($0.value) 筆").font(.footnote) }
                ForEach(summary.byDeviceModel.sorted { $0.key < $1.key }, id: \.key) { Text("裝置 \($0.key)：\($0.value) 筆").font(.footnote) }
            }
        }
    }

    private func block(_ start: Int) -> Int { summary.byHour[start..<start + 6].reduce(0, +) }

    private func row(_ title: String, _ count: Int, of total: Int? = nil) -> some View {
        HStack {
            Text(title).font(.subheadline)
            Spacer()
            if let total, total > 0 {
                Text("\(count)（\((Double(count) / Double(total)).formatted(.percent.precision(.fractionLength(0)))))").monospacedDigit()
            } else {
                Text("\(count)").monospacedDigit()
            }
        }
    }
}
#endif

private struct SettingsView: View {
    @ObservedObject var model: AppModel
    @State private var confirmClear = false

    var body: some View {
        Form {
            Section("資料來源") {
                DataSourceNote(mode: model.mode)
                if model.mode == .appleHealth {
                    // M2, BR-01. Must list every type HealthKitProvider requests; privacy_audit checks the match.
                    Text("僅請求讀取 HRV、心率、靜息心率、心跳序列、步數、呼吸率、血氧飽和度與睡眠。")
                    Button("請求 Apple 健康讀取權限") { Task { await model.requestAccess() } }
                        .disabled(model.busy || model.dashboard?.paused == true)
                    if let message = model.accessMessage { Text(message).font(.footnote) }
                    Text("可在 Apple 健康管理資料存取。空結果可能來自量測、同步或讀取範圍。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Button("重新整理") { Task { await model.refresh() } }
                    .disabled(model.busy || model.dashboard?.paused == true)
            }
            #if DEBUG && os(iOS)
            if model.mode == .appleHealth && model.dashboard?.paused != true { SDNNEvidenceSection() }
            #endif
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
                // RQ-040, BR-22. The same guide as on Today, so there is only one explanation to keep right.
                GuideLink(nil)
                Text("0–100 分數尚未啟用。").font(.subheadline).foregroundStyle(.secondary)
                DisclosureGroup("量測方法與科學參考") {
                    Text("本 App 顯示的 HRV 採 SDNN，單位是毫秒。參考文獻包括 ESC／NASPE Task Force（1996）、Shaffer & Ginsberg（2017）及 Kim 等人（2018）。")
                        .font(.footnote)
                }
                Text("版本 \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.4.0")")
                    .font(.footnote)
            }
        }
        .confirmationDialog("清除這個來源的本機紀錄？", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("清除並暫停匯入", role: .destructive) { Task { await model.clear() } }
            Button("取消", role: .cancel) {}
        } message: {
            Text("這會清除 App 的本機量測、基準、同步進度和你記下的感受。")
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
        case .respiratoryRate: "呼吸率"
        case .oxygenSaturation: "血氧飽和度"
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
    var summary: String { AssessmentText.summary(status: status, direction: direction) }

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
    var note: String? {
        switch self {
        case .queued: String(localized: "已送出給 Apple Watch")
        case .failed: String(localized: "無法送出給 Apple Watch，下次更新時會重試")
        case .idle, .unavailable: nil
        }
    }
}
#endif

private extension Reason {
    var explanation: LocalizedStringKey {
        switch self {
        case .paused: "想繼續的話，到設定按恢復就好。"
        case .sourceUnavailable: "這台裝置現在提供不了這項資料，可以到設定看看來源。"
        case .queryUnavailable: "晚點再重新整理看看，或先到趨勢看之前存下的紀錄。"
        case .storageUnavailable: "手機暫時存不了資料，過一會兒再試一次。"
        case .noVisibleSamples: "有新的量測就會出現在這裡，也可以到設定看看資料來源。"
        case .invalidData: "這筆的時間、單位或數字沒通過檢查，我們等下一筆。"
        case .contextUnknown: "不確定這筆是在什麼情況下量的，所以先不比較。你可以先看數字和量測時間。"
        case .activeContext: "這筆是在活動中量的，要跟類似活動時的紀錄比才有意義。"
        case .unsupportedSource: "這個來源或量測方式，還沒有可以參考的範圍。"
        case .policyUnavailable: "這類量測要怎麼比較，我們還在確認。"
        case .stale: "請以上面的量測時間為準，有新的一筆時這裡會更新。"
        case .baselineInsufficient: "再多幾筆相似情況下的量測，就能找出你的平常範圍。"
        case .baselineFlat: "之前的數字都很接近，暫時還畫不出有用的範圍。"
        case .belowReference: "這筆的心跳間隔變化（HRV），比你在相似情況下的平常範圍低。"
        case .withinReference: "這筆的心跳間隔變化（HRV），落在你相似情況下的平常範圍裡。"
        case .aboveReference: "這筆的心跳間隔變化（HRV），比你在相似情況下的平常範圍高。"
        }
    }
}
