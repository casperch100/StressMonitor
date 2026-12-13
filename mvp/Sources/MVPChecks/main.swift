import Foundation
import StressApplication
import StressDomain
import StressInfrastructure
import StressPresentation

private struct Failure: Error, CustomStringConvertible {
    let description: String
}
private func require(_ condition: Bool, _ hint: String, line: UInt = #line) throws {
    if !condition { throw Failure(description: "\(hint) at line \(line)") }
}

private let now = Date(timeIntervalSince1970: 1_788_785_400)
private func utc() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}

private func makeSample(_ id: String, _ metric: Metric = .sdnn, value: Double = 42,
                        end: Date, context: Context = .rest, source: String = "synthetic-watch") -> Sample {
    Sample(id: id, metric: metric, value: value, unit: metric.unit,
           start: end.addingTimeInterval(-60), end: end, observedAt: end.addingTimeInterval(1),
           profile: Profile(source: source, protocolID: "fixture-v1", context: context, durationGroup: "short"))
}

private struct ScriptedProvider: HealthDataProvider {
    let batches: [Metric: Batch]
    func authorize() async -> Access { .completed }
    func read(since: Date, asOf: Date, cursors: [Metric: Cursor]) async -> [Metric: Batch] { batches }
}

/// Counts step queries and answers with a fixed reading, behind the synthetic samples.
private final class CountingProvider: HealthDataProvider, @unchecked Sendable {
    let base = MockHealthDataProvider(calendar: utc())
    let reading: StepsReading
    private let lock = NSLock()
    private var calls = 0
    var stepCalls: Int { lock.withLock { calls } }
    init(reading: StepsReading) { self.reading = reading }
    func authorize() async -> Access { .completed }
    func read(since: Date, asOf: Date, cursors: [Metric: Cursor]) async -> [Metric: Batch] {
        await base.read(since: since, asOf: asOf, cursors: cursors)
    }
    func dailySteps(dayStart: Date, asOf: Date) async -> StepsReading {
        lock.withLock { calls += 1 }
        return reading
    }
}

private final class MovableClock: @unchecked Sendable {
    private let lock = NSLock()
    private var time: Date
    init(_ time: Date) { self.time = time }
    var now: Date {
        get { lock.withLock { time } }
        set { lock.withLock { time = newValue } }
    }
}

/// Synthetic samples behind a provider that does not declare provenance, as a real source would.
private struct HealthLabelledProvider: HealthDataProvider {
    let base = MockHealthDataProvider(calendar: utc())
    func authorize() async -> Access { .completed }
    func read(since: Date, asOf: Date, cursors: [Metric: Cursor]) async -> [Metric: Batch] {
        await base.read(since: since, asOf: asOf, cursors: cursors)
    }
}

private actor SequenceProvider: HealthDataProvider {
    private var batches: [[Metric: Batch]]
    init(_ batches: [[Metric: Batch]]) { self.batches = batches }
    func authorize() async -> Access { .completed }
    func read(since: Date, asOf: Date, cursors: [Metric: Cursor]) async -> [Metric: Batch] {
        batches.isEmpty ? [:] : batches.removeFirst()
    }
}

private actor PendingProvider: HealthDataProvider {
    private var reader: CheckedContinuation<[Metric: Batch], Never>?
    private var ready: CheckedContinuation<Void, Never>?
    func authorize() async -> Access { .completed }
    func read(since: Date, asOf: Date, cursors: [Metric: Cursor]) async -> [Metric: Batch] {
        await withCheckedContinuation {
            reader = $0
            ready?.resume()
            ready = nil
        }
    }
    func waitUntilRead() async {
        if reader == nil { await withCheckedContinuation { ready = $0 } }
    }
    func deliver(_ value: [Metric: Batch]) {
        reader?.resume(returning: value)
        reader = nil
    }
}

private final class FaultStore: SnapshotStore, @unchecked Sendable {
    private let lock = NSLock()
    private let underlying: LocalStore
    private var nextWriteFails = false
    init(_ underlying: LocalStore) { self.underlying = underlying }
    func failNextWrite() { lock.withLock { nextWriteFails = true } }
    func load() throws -> Snapshot { try underlying.load() }
    func save(_ snapshot: Snapshot) throws {
        let fails = lock.withLock {
            let previous = nextWriteFails
            nextWriteFails = false
            return previous
        }
        if fails { throw Failure(description: "synthetic write failure") }
        try underlying.save(snapshot)
    }
}

private func service(_ provider: any HealthDataProvider, _ store: any SnapshotStore, policy: ResearchPolicy? = .synthetic) -> MVPService {
    MVPService(provider: provider, store: store, policy: policy, clock: { now }, calendar: { utc() })
}

private func offlineFlow(_ disk: LocalStore) async throws {
    let provider = MockHealthDataProvider(calendar: utc())
    let app = service(provider, disk)
    let first = await app.refresh()
    try require(first.current.status == .ready && first.current.baseline != nil, "synthetic comparison is ready")
    try require(first.heartRate?.value == 68 && first.restingHeartRate?.value == 56, "separate HR and RHR")
    try require(first.heartRate?.end != first.restingHeartRate?.end, "dates are independent")
    try require(first.signals[.heartbeatSeries]?.series?.gapCount == 1, "series summary")
    try require((first.signals[.heartbeatSeries]?.series?.observationDelay ?? -1) > 0, "series timing evidence")
    try require(first.days.count == 7 && first.days.last?.isOpen == true, "seven calendar days")
    try require(first.days.contains(where: { $0.samples.isEmpty }), "empty days remain open gaps")
    try require(first.days.last?.samples.count == 3, "today observations")
    let repeated = await app.refresh()
    try require(first.history == repeated.history, "retries do not duplicate historical versions")
    let reopened = await service(provider, disk).dashboard()
    try require(reopened.current == repeated.current && reopened.history == repeated.history, "reopen persisted data")
    let raw = try JSONSerialization.jsonObject(with: JSONEncoder().encode(reopened.current)) as? [String: Any]
    try require(raw?["score"] is NSNull, "score is explicitly null")
    var injected = raw ?? [:]
    injected["score"] = 80
    let tampered = try JSONSerialization.data(withJSONObject: injected)
    try require((try? JSONDecoder().decode(Assessment.self, from: tampered)) == nil, "non-null score rejected")
}

private func watchDemoPayload(_ disk: LocalStore) async throws {
    let provider = MockHealthDataProvider(calendar: utc())
    let dashboard = await service(provider, disk).refresh()
    let synthetic = dashboard.current
    let raw = await service(provider, LocalStore(directory: disk.directory.appendingPathComponent("raw")), policy: nil).refresh()
    try require(WatchDemoSummary(raw) == nil, "unapproved policy cannot produce a Watch payload")

    // ADR-011. Real data now reaches the person's own Watch, always labelled as Apple Health and never as synthetic.
    let healthService = service(HealthLabelledProvider(), LocalStore(directory: disk.directory.appendingPathComponent("health")))
    let health = await healthService.refresh()
    try require(health.provenance == .health && dashboard.provenance == .synthetic, "provider provenance reaches the dashboard")
    guard let healthSummary = WatchDemoSummary(health) else { throw Failure(description: "real Watch summary is missing") }
    try require(healthSummary.provenance == .health, "a real summary is labelled Apple Health")
    try require(!healthSummary.isStale(at: .distantFuture), "no unapproved freshness parameter is applied to real data on the Watch")
    // ADR-011. Paused data never leaves the iPhone; the iPhone retracts instead.
    let paused = await healthService.setPaused(true)
    try require(WatchDemoSummary(paused) == nil, "a paused dashboard produces no Watch payload")
    // ADR-011. With nothing to show, the iPhone retracts instead of sending an empty summary.
    let empty = await service(MockHealthDataProvider(scenario: .missing, calendar: utc()), LocalStore(directory: disk.directory.appendingPathComponent("empty"))).refresh()
    try require(empty.current.value == nil && empty.heartRate == nil, "missing scenario has no values")
    try require(WatchDemoSummary(empty) == nil, "a dashboard with nothing to show produces no Watch payload")

    guard let summary = WatchDemoSummary(dashboard) else {
        throw Failure(description: "synthetic Watch payload is missing")
    }
    try require(summary.provenance == .synthetic, "a synthetic summary stays labelled synthetic")
    try require(summary.hrv == synthetic.value && summary.measuredAt == synthetic.measuredAt &&
                summary.lower == synthetic.baseline?.lower && summary.direction == synthetic.direction,
                "Watch preserves the synthetic measurement and comparison")
    let encoded = try JSONEncoder().encode(summary)
    try require(WatchDemoSummary.decode(encoded) == summary, "Watch payload round trip")
    try require(summary.heartRate == 68 && summary.heartRateMeasuredAt == dashboard.heartRate?.end, "Watch carries the synthetic heart rate and its own time")
    var fields = try JSONSerialization.jsonObject(with: encoded) as? [String: Any] ?? [:]
    // ADR-011. The whitelist: no respiration, blood oxygen, feelings, series or raw samples.
    let allowed: Set<String> = ["schema", "provenance", "status", "direction", "hrv", "lower", "upper", "measuredAt", "calculatedAt", "steps", "heartRate", "heartRateMeasuredAt"]
    try require(Set(fields.keys) == allowed, "Watch payload includes only the display fields")
    try require(WatchDemoSummary.contextKey.hasSuffix(".v2") && WatchDemoSummary.retractedKey.hasSuffix(".v2"), "schema 2 uses new context keys")
    fields["schema"] = 3
    let unsupported = try JSONSerialization.data(withJSONObject: fields)
    try require(WatchDemoSummary.decode(unsupported) == nil, "unsupported Watch payload schema")

    // P1-1. A restored companion summary cannot hide a newer local result.
    let older = try shifted(summary, calculatedBy: -3_600)
    let newer = try shifted(summary, calculatedBy: 60)
    try require(!WatchDemoSummary.companion(older, isNewerThan: summary), "older companion yields to local")
    try require(WatchDemoSummary.companion(newer, isNewerThan: summary), "newer companion replaces local")
    try require(WatchDemoSummary.companion(older, isNewerThan: nil), "companion fills a missing local result")

    // P1-2. Freshness follows the measurement at display time.
    let measured = try unwrapped(summary.measuredAt, "synthetic measurement time")
    let freshFor = ResearchPolicy.synthetic.freshFor
    try require(!summary.isStale(at: measured.addingTimeInterval(freshFor)), "fresh at the policy boundary")
    try require(summary.isStale(at: measured.addingTimeInterval(freshFor + 1)), "stale after the policy window")

    // P3-7. The Watch accepts a newer summary, keeps a newer one it has, and drops it on retraction.
    let summaryContext = WatchDemoContext([WatchDemoSummary.contextKey: encoded])
    try require(summaryContext == .summary(summary), "summary context is read")
    try require(WatchDemoContext([WatchDemoSummary.retractedKey: true]) == .retracted, "retraction context is read")
    try require(WatchDemoContext([WatchDemoSummary.retractedKey: false]) == nil, "false retraction is ignored")
    try require(WatchDemoContext([:]) == nil, "empty context is ignored")
    try require(WatchDemoContext(["other": true]) == nil, "unknown context is ignored")
    try require(WatchDemoContext([WatchDemoSummary.contextKey: Data("{}".utf8)]) == nil, "corrupt summary is ignored")
    try require(WatchDemoContext([WatchDemoSummary.contextKey: unsupported]) == nil, "unsupported schema is ignored")
    try require(WatchDemoContext.retracted.applied(to: summary) == nil, "retraction clears the iPhone summary")
    try require(WatchDemoContext.retracted.applied(to: nil) == nil, "retraction without a summary stays empty")
    try require(WatchDemoContext.summary(older).applied(to: summary) == summary, "older summary keeps the newer one")
    try require(WatchDemoContext.summary(newer).applied(to: summary) == newer, "newer summary replaces the older one")
    try require(WatchDemoContext.summary(summary).applied(to: nil) == summary, "summary after retraction is shown again")
}

/// TC-010-G / DC-10. The range gauge is a position on the person's own range, never a score.
private func rangeGauge(_ disk: LocalStore) async throws {
    func model(_ status: Status, _ direction: Direction? = nil, value: Double? = 43,
               lower: Double? = 37, upper: Double? = 51, median: Double? = 44) -> RangeGaugeModel {
        RangeGaugeModel(status: status, direction: direction, value: value, lower: lower, upper: upper, median: median)
    }
    func near(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-9 }

    // Within: the visible span follows the value and the range, with 0.75 x the range as padding.
    let within = model(.ready, .within)
    try require(within.mode == .within && within.isVisible && within.hasBand, "within shows the band")
    try require(near(within.domain.lowerBound, 26.5) && near(within.domain.upperBound, 61.5), "within domain")
    try require(near(within.position(43), (43 - 26.5) / 35), "within position")
    try require(within.position(37) < within.position(43) && within.position(43) < within.position(51), "band brackets the value")

    // Above and below stretch the span so the value stays on the scale.
    let above = model(.ready, .above, value: 58)
    try require(above.mode == .above && near(above.domain.upperBound, 68.5), "above domain")
    try require(above.position(58) > above.position(51), "above sits beyond the band")
    let below = model(.ready, .below, value: 30)
    try require(below.mode == .below && near(below.domain.lowerBound, 19.5), "below domain")
    try require(below.position(30) < below.position(37), "below sits before the band")

    // Boundaries: a value on the edge of the range keeps the band whole and visible.
    let edge = model(.ready, .within, value: 37)
    try require(edge.mode == .within && edge.position(37) > 0, "value on the lower edge")
    let narrow = model(.ready, .within, value: 44.5, lower: 44, upper: 45, median: 44.5)
    try require(near(narrow.domain.lowerBound, 40) && near(narrow.domain.upperBound, 49), "padding is at least 4 ms")

    // No range to compare with: marker only, plus or minus 15 ms.
    for status in [Status.buildingBaseline, .policyUnavailable] {
        let m = model(status, nil, lower: nil, upper: nil, median: nil)
        try require(m.mode == .noBaseline && m.isVisible && !m.hasBand, "\(status) has no band")
        try require(near(m.domain.lowerBound, 28) && near(m.domain.upperBound, 58), "\(status) domain")
    }
    try require(!model(.ready, .within, lower: 51, upper: 37).hasBand, "an inverted range is not drawn")

    // Stale keeps the range when it has one and is never presented as current.
    try require(model(.stale).mode == .stale && model(.stale).hasBand, "stale with a range")
    try require(model(.stale, lower: nil, upper: nil, median: nil).mode == .stale &&
                !model(.stale, lower: nil, upper: nil, median: nil).hasBand, "stale without a range")

    // Hidden: states that must not draw a gauge, and ready without a value or direction.
    for status in [Status.paused, .sourceUnavailable, .unavailable, .noVisibleSamples, .invalidData, .contextExcluded] {
        try require(model(status).mode == .hidden && !model(status).isVisible, "\(status) is hidden")
    }
    try require(model(.ready, .within, value: nil).mode == .hidden, "ready without a value is hidden")
    try require(model(.ready, nil).mode == .hidden, "ready without a direction is hidden")

    // Position never leaves the scale.
    try require(within.position(10_000) == 1 && within.position(-10_000) == 0, "position is clamped")

    // Text equivalent: value, unit and range, no score or percentage.
    try require(within.spoken == "HRV 43 毫秒，平常範圍 37 到 51 毫秒", "spoken with a range")
    try require(model(.buildingBaseline, nil, lower: nil, upper: nil, median: nil).spoken == "HRV 43 毫秒，還沒有可比較的平常範圍", "spoken without a range")
    try require(model(.paused).spoken.isEmpty, "hidden has no text")
    for text in [within.spoken, above.spoken, below.spoken] {
        try require(!text.contains("分數") && !text.contains("%") && !text.contains("分"), "no score wording")
    }

    // The same rules through a real assessment from the synthetic service.
    let dashboard = await service(MockHealthDataProvider(calendar: utc()), disk).refresh()
    let fromAssessment = RangeGaugeModel(dashboard.current)
    try require(fromAssessment.isVisible && fromAssessment.value == dashboard.current.value, "gauge from an assessment")
    try require(fromAssessment.lower == dashboard.current.baseline?.lower && fromAssessment.upper == dashboard.current.baseline?.upper, "gauge range comes from the baseline")
}

/// BR-19. Short times for the screens.
private func displayTime(_ disk: LocalStore) async throws {
    let calendar = utc()
    let locale = Locale(identifier: "zh_Hant_TW")
    let reference = now
    let time = reference.addingTimeInterval(-1_200)
    let sameDay = DisplayTime.text(time, now: reference, calendar: calendar, locale: locale)
    try require(sameDay.hasPrefix("今天 "), "today is named")
    try require(!sameDay.contains("2026"), "no year for today")
    let earlier = DisplayTime.text(reference.addingTimeInterval(-86_400 * 2), now: reference, calendar: calendar, locale: locale)
    try require(!earlier.hasPrefix("今天") && earlier.contains("/") && !earlier.contains("2026"), "earlier day shows month and day")
    let lastYear = DisplayTime.text(reference.addingTimeInterval(-86_400 * 400), now: reference, calendar: calendar, locale: locale)
    try require(lastYear.contains("2025"), "another year shows the year")
}

/// TC-036 / DC-11 / BR-20. Today's steps are background information, never an input to the assessment.
private func dailySteps(_ disk: LocalStore) async throws {
    func store(_ name: String) -> LocalStore { LocalStore(directory: disk.directory.appendingPathComponent(name)) }

    // The synthetic source gives a fixed, repeatable count for the day so far (12:50 UTC of 9,600 steps a day).
    let dashboard = await service(MockHealthDataProvider(calendar: utc()), store("steps-mock")).refresh()
    try require(dashboard.steps == .count(5_130, asOf: now), "synthetic steps for the day so far")

    // Missing and failing scenarios stay empty. A provider that does not declare steps is empty too.
    for scenario in [MockHealthDataProvider.Scenario.missing, .queryError] {
        let empty = await service(MockHealthDataProvider(scenario: scenario, calendar: utc()), store("steps-\(scenario)")).refresh()
        try require(empty.steps == .none, "\(scenario) has no steps")
    }
    let labelled = await service(HealthLabelledProvider(), store("steps-health")).refresh()
    try require(labelled.steps == .none, "a provider without steps reports none")

    // Steps do not touch the assessment: same evidence, same status, same score.
    try require(labelled.current.hasSameEvidence(as: dashboard.current), "assessment ignores steps")
    try require(labelled.current.score == dashboard.current.score, "score stays closed")

    // Pause stops the query and hides the count; clear leaves nothing behind.
    let counting = CountingProvider(reading: .count(1_200, asOf: now))
    let app = service(counting, store("steps-pause"))
    let live = await app.refresh()
    try require(live.steps == .count(1_200, asOf: now) && counting.stepCalls == 1, "steps are read on refresh")
    let paused = await app.setPaused(true)
    try require(paused.steps == .none, "paused hides steps")
    _ = await app.refresh()
    try require(counting.stepCalls == 1, "a paused app does not query steps")
    let cleared = await app.clear()
    try require(cleared.steps == .none, "clear leaves no steps")

    // Zero is a real statistic, a negative number is not.
    let zero = await service(CountingProvider(reading: .count(0, asOf: now)), store("steps-zero")).refresh()
    try require(zero.steps == .count(0, asOf: now), "a zero statistic is kept")
    let negative = await service(CountingProvider(reading: .count(-5, asOf: now)), store("steps-negative")).refresh()
    try require(negative.steps == .none, "a negative count is refused")

    // Yesterday's count is never shown today.
    let clock = MovableClock(now)
    let moving = MVPService(provider: CountingProvider(reading: .count(4_000, asOf: now)), store: store("steps-clock"),
                            policy: .synthetic, clock: { clock.now }, calendar: { utc() })
    try require(await moving.refresh().steps == .count(4_000, asOf: now), "steps on the day of the query")
    clock.now = now.addingTimeInterval(86_400)
    try require(await moving.dashboard().steps == .none, "the next day starts empty")
}

/// The synthetic source without respiration and oxygen, to show that they never reach the assessment.
private struct WithoutRespirationAndOxygen: HealthDataProvider {
    let base = MockHealthDataProvider(calendar: utc())
    var provenance: DataProvenance { .health }
    func authorize() async -> Access { .completed }
    func read(since: Date, asOf: Date, cursors: [Metric: Cursor]) async -> [Metric: Batch] {
        var batches = await base.read(since: since, asOf: asOf, cursors: cursors)
        batches[.respiratoryRate] = nil
        batches[.oxygenSaturation] = nil
        return batches
    }
}

/// TC-037, TC-038 / BR-21. Respiration and blood oxygen: latest sample, own time, no judgement, zero weight.
private func vitals(_ disk: LocalStore) async throws {
    func store(_ name: String) -> LocalStore { LocalStore(directory: disk.directory.appendingPathComponent(name)) }
    let recent = now.addingTimeInterval(-3_600)

    // The synthetic source has both, each with its own time.
    let full = await service(MockHealthDataProvider(calendar: utc()), store("vitals-mock")).refresh()
    try require(full.respiratoryRate?.value == 15 && full.respiratoryRate?.unit == "br/min", "synthetic respiration")
    try require(full.oxygenSaturation?.value == 97 && full.oxygenSaturation?.unit == "%", "synthetic blood oxygen")
    try require(full.respiratoryRate?.end != full.oxygenSaturation?.end && full.oxygenSaturation?.end != full.heartRate?.end, "each keeps its own time")

    // Zero weight: the assessment, its status and the closed score are identical without them.
    let without = await service(WithoutRespirationAndOxygen(), store("vitals-without")).refresh()
    try require(without.respiratoryRate == nil && without.oxygenSaturation == nil, "absent stays absent")
    try require(without.current.hasSameEvidence(as: full.current) && without.current.status == full.current.status, "assessment ignores them")
    try require(without.current.score == full.current.score, "score stays closed")

    // Values that cannot be a measurement are not shown. 100 is the definitional upper bound of a percentage.
    func oxygen(_ value: Double) async -> Sample? {
        let sample = makeSample("o2", .oxygenSaturation, value: value, end: recent)
        let batches: [Metric: Batch] = [.oxygenSaturation: Batch(.observed, samples: [sample], latestID: sample.id)]
        return await service(ScriptedProvider(batches: batches), store("vitals-o2-\(value)")).refresh().oxygenSaturation
    }
    let ninetySeven = await oxygen(97)
    let hundred = await oxygen(100)
    try require(ninetySeven?.value == 97 && hundred?.value == 100, "valid percentages are shown")
    for bad in [100.0001, 101, 0, -3, Double.nan] {
        try require(await oxygen(bad) == nil, "\(bad) is not shown")
    }
    func breaths(_ value: Double) async -> Sample? {
        let sample = makeSample("rr", .respiratoryRate, value: value, end: recent)
        let batches: [Metric: Batch] = [.respiratoryRate: Batch(.observed, samples: [sample], latestID: sample.id)]
        return await service(ScriptedProvider(batches: batches), store("vitals-rr-\(value)")).refresh().respiratoryRate
    }
    try require(await breaths(16)?.value == 16, "a valid rate is shown")
    for bad in [0.0, -1, Double.infinity] { try require(await breaths(bad) == nil, "\(bad) is not shown") }

    // Only the latest sample is kept.
    let older = makeSample("rr-old", .respiratoryRate, value: 14, end: recent.addingTimeInterval(-7_200))
    let newer = makeSample("rr-new", .respiratoryRate, value: 17, end: recent)
    let two: [Metric: Batch] = [.respiratoryRate: Batch(.observed, samples: [older, newer], latestID: newer.id)]
    let latest = await service(ScriptedProvider(batches: two), store("vitals-latest")).refresh()
    try require(latest.respiratoryRate?.id == "rr-new" && latest.respiratoryRate?.value == 17, "the latest sample wins")

    // Paused hides them; missing and failing sources stay empty.
    let app = service(MockHealthDataProvider(calendar: utc()), store("vitals-pause"))
    _ = await app.refresh()
    let paused = await app.setPaused(true)
    try require(paused.respiratoryRate == nil && paused.oxygenSaturation == nil, "paused hides them")
    for scenario in [MockHealthDataProvider.Scenario.missing, .queryError] {
        let empty = await service(MockHealthDataProvider(scenario: scenario, calendar: utc()), store("vitals-\(scenario)")).refresh()
        try require(empty.respiratoryRate == nil && empty.oxygenSaturation == nil, "\(scenario) has neither")
    }
}

/// TC-037, TC-038. Value, unit and time; never a judgement.
private func vitalsDisplay(_ disk: LocalStore) async throws {
    let calendar = utc()
    let locale = Locale(identifier: "zh_Hant_TW")
    let rate = VitalsDisplay.text(.respiratoryRate, value: 16, at: now, now: now, calendar: calendar, locale: locale)
    try require(rate.value == "16 次／分" && rate.detail?.hasPrefix("今天") == true, "respiration with unit and time")
    let oxygen = VitalsDisplay.text(.oxygenSaturation, value: 97, at: now, now: now, calendar: calendar, locale: locale)
    try require(oxygen.value == "97 %" && oxygen.detail?.hasPrefix("今天") == true, "blood oxygen with unit and time")
    let older = VitalsDisplay.text(.oxygenSaturation, value: 96.5, at: now.addingTimeInterval(-86_400 * 2), now: now, calendar: calendar, locale: locale)
    try require(older.value == "96.5 %" && older.detail?.hasPrefix("今天") == false, "an older reading shows its date")
    let none1 = VitalsDisplay.text(.respiratoryRate, value: nil, at: nil, now: now, calendar: calendar, locale: locale)
    let none2 = VitalsDisplay.text(.oxygenSaturation, value: nil, at: nil, now: now, calendar: calendar, locale: locale)
    try require(none1.value == "暫無資料" && none1.detail == nil, "respiration missing is neutral")
    try require(none2.value == "暫無資料" && none2.detail == nil, "blood oxygen missing is neutral")
    let words = ["正常", "偏低", "偏高", "異常", "警示", "風險", "缺氧", "過快", "過慢", "不足", "建議", "就醫"]
    for text in [rate.value, rate.detail ?? "", oxygen.value, oxygen.detail ?? "", older.value, none1.value, none2.value] {
        for word in words { try require(!text.contains(word), "no judgement wording: \(word)") }
    }
}

/// TC-011-R / BR-11. Titles name "this measurement" (這筆), never "this time" (這次), and the Apple Health
/// source line says when it last read successfully.
private func freshnessWording(_ disk: LocalStore) async throws {
    let all: [Status] = [.paused, .sourceUnavailable, .unavailable, .noVisibleSamples, .invalidData,
                         .contextExcluded, .policyUnavailable, .stale, .buildingBaseline, .ready]
    for status in all {
        let title: String = status.title
        try require(!title.contains("這次"), "\(status) title does not say 這次: \(title)")
    }
    try require(Status.contextExcluded.title == "這筆先不拿來比較", "context excluded wording")
    try require(Status.policyUnavailable.title == "先看看這筆數字", "policy unavailable wording")
    try require(AssessmentText.summary(status: .ready, direction: .within) == "跟你平常差不多", "within wording (2026-12-13 rewrite)")
    // AC-010 (2026-12-13). Not comparable but measured: lead with the number, not with "not compared".
    for status in [Status.contextExcluded, .policyUnavailable, .buildingBaseline] {
        try require(AssessmentText.leadsWithValue(status: status, value: 43), "\(status) leads with the value")
        try require(!AssessmentText.leadsWithValue(status: status, value: nil), "\(status) without a value keeps its title")
    }
    for status in [Status.ready, .stale, .paused, .noVisibleSamples, .invalidData, .sourceUnavailable, .unavailable] {
        try require(!AssessmentText.leadsWithValue(status: status, value: 43), "\(status) keeps its title")
    }
    try require(AssessmentText.notComparedNote == "還不跟你的平常比較", "the quiet note under the number")
    // docs/27 (2026-12-13). The approved rewrite: plain, second person, still no judgement or reassurance.
    let approved: [Status: String] = [.paused: "讀取先暫停了", .sourceUnavailable: "目前拿不到資料", .unavailable: "剛剛沒更新成功",
        .noVisibleSamples: "還沒有量測可以看", .invalidData: "這筆資料先不解讀", .stale: "這是一陣子前的量測",
        .buildingBaseline: "還在認識你的平常", .ready: "可以跟你平常比了"]
    for (status, text) in approved { try require(status.title == text, "\(status) wording") }
    try require(AssessmentText.summary(status: .ready, direction: .below) == "比你平常低"
        && AssessmentText.summary(status: .ready, direction: .above) == "比你平常高", "direction wording")
    for status in [Status.paused, .sourceUnavailable, .unavailable, .noVisibleSamples, .invalidData, .contextExcluded,
                   .policyUnavailable, .stale, .buildingBaseline, .ready] {
        for word in ["別擔心", "放輕鬆", "壓力大", "要注意", "這次"] { try require(!status.title.contains(word), "\(status) avoids \(word)") }
    }

    let calendar = utc()
    let locale = Locale(identifier: "zh_Hant_TW")
    let read = SourceText.appleHealth(lastRead: now.addingTimeInterval(-600), now: now, calendar: calendar, locale: locale)
    try require(read.hasPrefix("資料來源：Apple 健康 · 上次成功讀取 今天 "), "last successful read is named: \(read)")
    let never = SourceText.appleHealth(lastRead: nil, now: now, calendar: calendar, locale: locale)
    try require(never == "資料來源：Apple 健康 · 尚未成功讀取", "no read yet is said plainly")
}

/// TC-036. Wording stays neutral: a count and a time, no goal, no progress, no judgement.
private func stepsDisplay(_ disk: LocalStore) async throws {
    let calendar = utc()
    let locale = Locale(identifier: "zh_Hant_TW")
    let shown = StepsDisplay.text(count: 3_450, asOf: now, now: now, calendar: calendar, locale: locale)
    try require(shown.value == "3,450 步", "count with a thousands separator")
    try require(shown.detail?.hasPrefix("截至 今天") == true, "as-of time names today")
    let empty = StepsDisplay.text(count: nil, asOf: nil, now: now, calendar: calendar, locale: locale)
    try require(empty.value == "暫無資料" && empty.detail == nil, "empty is neutral and never 0")
    let zero = StepsDisplay.text(count: 0, asOf: now, now: now, calendar: calendar, locale: locale)
    try require(zero.value == "0 步", "a real zero is shown")
    for text in [shown.value, shown.detail ?? "", empty.value, zero.value] {
        for word in ["目標", "達成", "%", "燃燒", "活躍", "不足", "加油"] {
            try require(!text.contains(word), "no judgement wording: \(word)")
        }
    }
}

private func shifted(_ summary: WatchDemoSummary, calculatedBy seconds: TimeInterval) throws -> WatchDemoSummary {
    var fields = try JSONSerialization.jsonObject(with: JSONEncoder().encode(summary)) as? [String: Any] ?? [:]
    let calculated = summary.calculatedAt.addingTimeInterval(seconds)
    fields["calculatedAt"] = calculated.timeIntervalSinceReferenceDate
    guard let result = WatchDemoSummary.decode(try JSONSerialization.data(withJSONObject: fields)),
          result.calculatedAt == calculated else {
        throw Failure(description: "shifted Watch payload")
    }
    return result
}

private func unwrapped<T>(_ value: T?, _ label: String) throws -> T {
    guard let value else { throw Failure(description: "\(label) is missing") }
    return value
}

private func abnormalPaths(_ disk: LocalStore) async throws {
    let cases: [(MockHealthDataProvider.Scenario, Status)] = [
        (.missing, .noVisibleSamples), (.stale, .stale), (.invalid, .invalidData),
        (.active, .contextExcluded), (.queryError, .unavailable),
    ]
    for (index, item) in cases.enumerated() {
        let isolated = LocalStore(directory: disk.directory.appendingPathComponent(String(index)))
        let model = service(MockHealthDataProvider(scenario: item.0, calendar: utc()), isolated)
        let view = await model.refresh()
        try require(view.current.status == item.1 && view.current.direction == nil, "abnormal status \(item.1)")
        if item.1 == .invalidData {
            try require(view.history.contains { $0.status == .invalidData }, "invalid latest stays visible as a status")
            try require(!view.days.flatMap(\.samples).contains { $0.value == -1 }, "invalid values are omitted from chart")
        }
    }
    let unsupported = service(ScriptedProvider(batches: [.sdnn: Batch(.sourceUnavailable)]), disk)
    try require(await unsupported.refresh().current.status == .sourceUnavailable, "platform unavailable")
}

private func baselinesAndCalendar(_: LocalStore) async throws {
    let calendar = utc()
    let target = makeSample("target", value: 25, end: now.addingTimeInterval(-300))
    var readings = [10.0, 20, 30, 40].enumerated().map {
        makeSample("day\($0.offset)", value: $0.element, end: target.end.addingTimeInterval(-Double($0.offset + 1) * 86_400))
    }
    readings += [
        readings[0], makeSample("hr", .heartRate, value: 90, end: target.end.addingTimeInterval(-500)),
        makeSample("other-source", value: 99, end: target.end.addingTimeInterval(-900), source: "other"),
        makeSample("exercise", value: 99, end: target.end.addingTimeInterval(-500), context: .active),
        makeSample("exact-start", value: 99, end: target.start),
        makeSample("future", value: 99, end: target.end.addingTimeInterval(400)),
    ]
    let result = Analysis.assess(target, history: readings, asOf: now, knownBy: now, calendar: calendar,
                                 policy: .synthetic, availability: .observed)
    try require(result.baseline?.lower == 17.5 && result.baseline?.upper == 32.5, "phase 2 expected baseline")
    try require(result.baseline?.dayCount == 4 && result.baseline?.evidence.count == 4, "filters incompatible observations")
    let raw = Analysis.assess(target, history: readings, asOf: now, knownBy: now, calendar: calendar,
                             policy: nil, availability: .observed)
    try require(raw.status == .policyUnavailable && raw.value == 25 && raw.baseline == nil, "live policy withheld")
    let sparse = Analysis.assess(target, history: [], asOf: now, knownBy: now, calendar: calendar,
                                policy: .synthetic, availability: .observed)
    try require(sparse.status == .buildingBaseline, "insufficient baseline")

    var eastern = calendar
    eastern.timeZone = TimeZone(identifier: "America/New_York")!
    let dstDay = eastern.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 12))!
    let zero = makeSample("zero", value: 0, end: dstDay.addingTimeInterval(-10))
    let future = makeSample("later", end: dstDay.addingTimeInterval(10))
    let days = Trends.days(in: [zero, future], count: 7, asOf: dstDay, calendar: eastern)
    try require(days.count == 7 && days.last?.end.timeIntervalSince(days.last!.date) == 23 * 3_600, "DST day length")
    try require(days.dropLast().allSatisfy { $0.samples.isEmpty }, "gap day no zero placeholder")
    try require(days.last?.samples.map(\.value) == [0], "actual zero valid, future excluded")
}

private func partialSyncAndDeletion(_ disk: LocalStore) async throws {
    let policy = ResearchPolicy.synthetic
    let target = makeSample("target", value: 26, end: now.addingTimeInterval(-300))
    let history = [10.0, 20, 30, 40].enumerated().map {
        makeSample("base\($0.offset)", value: $0.element, end: target.end.addingTimeInterval(-Double($0.offset + 1) * 86_400))
    }
    let revision1 = Cursor(data: Data([1]), lowerBound: now)
    let revision2 = Cursor(data: Data([2]), lowerBound: now)
    let heart = makeSample("hr", .heartRate, value: 70, end: target.end)
    let provider = SequenceProvider([
        [.sdnn: Batch(.observed, samples: history + [target], cursor: revision1, latestID: target.id)],
        [.sdnn: Batch(.unavailable, removed: [history[0].id], cursor: revision2),
         .heartRate: Batch(.observed, samples: [heart], latestID: heart.id)],
        [.sdnn: Batch(.noChanges), .heartRate: Batch(.noChanges)],
        [.sdnn: Batch(.observed, removed: [history[0].id], cursor: revision2, latestID: target.id)],
        [.sdnn: Batch(.noVisibleSamples)],
    ])
    let app = service(provider, disk, policy: policy)
    let initial = await app.refresh()
    try require(initial.current.baseline != nil, "initial history committed")
    let failed = await app.refresh()
    try require(failed.current.status == .unavailable && failed.heartRate?.value == 70, "partial success")
    try require(failed.signals[.sdnn]?.cursor == revision1 && failed.history == initial.history, "failed cursor and history retained")
    let same = await app.refresh()
    try require(same.current.status == .ready && same.history == initial.history, "incremental zero retains evidence")
    let deleted = await app.refresh()
    try require(deleted.signals[.sdnn]?.cursor == revision2, "new cursor persists with deletions")
    try require(deleted.current.status == .buildingBaseline, "baseline recalculated after tombstone")
    try require(!deleted.history.contains { $0.evidence.contains(history[0].id) }, "dependent historic results withdrawn")
    let nowInvisible = await app.refresh()
    try require(nowInvisible.current.status == .noVisibleSamples && nowInvisible.history == deleted.history, "empty read is not a deletion")
}

private func rollbackAndClear(_ disk: LocalStore) async throws {
    let fault = FaultStore(disk)
    let app = service(MockHealthDataProvider(calendar: utc()), fault)
    let initial = await app.refresh()
    fault.failNextWrite()
    let failed = await app.refresh()
    let stillStored = try disk.load()
    try require(failed.storageFailed && failed.revision == initial.revision && stillStored.revision == initial.revision, "transaction rollback")
    let retry = await app.refresh()
    try require(!retry.storageFailed && retry.revision == initial.revision + 1, "retry")
    let cleared = await app.clear()
    try require(cleared.paused && cleared.current.status == .paused && cleared.history.isEmpty, "clear and pause")
    let persisted = try disk.load()
    try require(persisted.samples.isEmpty && persisted.assessments.isEmpty && persisted.signals.isEmpty, "clear removes data and cursor")
    let reopened = service(MockHealthDataProvider(calendar: utc()), disk)
    try require(await reopened.refresh().current.status == .paused, "pause persists across restart")
    _ = await reopened.setPaused(false)
    try require(await reopened.refresh().current.status == .ready, "explicit resume")
}

private func inFlightClear(_ disk: LocalStore) async throws {
    let provider = PendingProvider()
    let app = service(provider, disk)
    let pending = Task { await app.refresh() }
    await provider.waitUntilRead()
    let cleared = await app.clear()
    let late = makeSample("late", end: now.addingTimeInterval(-20))
    await provider.deliver([.sdnn: Batch(.observed, samples: [late], latestID: late.id)])
    let result = await pending.value
    let persisted = try disk.load()
    try require(cleared.paused && result.paused && persisted.samples.isEmpty, "in-flight result cannot repopulate cleared store")
}

private func corruptStore(_ disk: LocalStore) async throws {
    try FileManager.default.createDirectory(at: disk.directory, withIntermediateDirectories: true)
    let file = disk.directory.appendingPathComponent("snapshot-v1.json")
    let corrupt = Data("corrupt fixture".utf8)
    try corrupt.write(to: file)
    let app = service(MockHealthDataProvider(calendar: utc()), disk)
    let unavailable = await app.refresh()
    let retained = try Data(contentsOf: file)
    try require(unavailable.storageFailed && retained == corrupt, "corrupt file preserved before explicit deletion")
    let cleared = await app.clear()
    try require(cleared.paused && !cleared.storageFailed, "explicit clear recovers unusable store")
}

private final class TestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var current: Date

    init(_ start: Date) { current = start }

    func date() -> Date { lock.withLock { current } }

    func advance(_ seconds: TimeInterval) {
        lock.withLock { current = current.addingTimeInterval(seconds) }
    }
}

private func inFlightMeasurement(_ disk: LocalStore) async throws {
    let provider = PendingProvider()
    let clock = TestClock(now)
    let app = MVPService(provider: provider, store: disk, policy: nil, clock: clock.date, calendar: utc)

    let pending = Task { await app.refresh() }
    await provider.waitUntilRead()
    let sample = makeSample("late-during-read", end: now.addingTimeInterval(15))
    clock.advance(20)
    let token = Cursor(data: Data([1]), lowerBound: now)
    await provider.deliver([.sdnn: Batch(.observed, samples: [sample], cursor: token, latestID: sample.id)])
    let result = await pending.value

    try require(result.current.value == sample.value, "new valid quantity should be visible")
    try require(result.history.contains { $0.sampleID == sample.id && $0.value == sample.value },
                "a valid quantity arriving during the query is not lost from history")
    try require(result.history.first?.calculatedAt == clock.date(), "history calculated after seeing the sample")
    try require(result.lastSuccessfulSyncAt == clock.date() && result.signals[.sdnn]?.cursor == token, "completed sync and cursor")
}

private func futureObservationRecovery(_ disk: LocalStore) async throws {
    let clock = TestClock(now)
    let valid = makeSample("future-replayed", end: now.addingTimeInterval(15))
    let early = Sample(id: valid.id, metric: valid.metric, value: valid.value, unit: valid.unit,
                       start: valid.start, end: valid.end, observedAt: now, profile: valid.profile)
    let provider = SequenceProvider([
        [.sdnn: Batch(.observed, samples: [early], latestID: early.id)],
        [.sdnn: Batch(.observed, samples: [valid], latestID: valid.id)],
        [.sdnn: Batch(.observed, samples: [valid], latestID: valid.id)],
    ])
    let app = MVPService(provider: provider, store: disk, policy: nil, clock: clock.date, calendar: utc)

    let rejected = await app.refresh()
    try require(rejected.current.status == .invalidData && rejected.current.value == nil, "future sample is rejected")
    clock.advance(20)
    let recovered = await app.refresh()
    try require(recovered.current.value == valid.value && recovered.current.status == .policyUnavailable,
                "same quantity can recover after a valid reobservation")
    try require(recovered.history.contains { $0.sampleID == valid.id && $0.value == valid.value },
                "recovered quantity contributes to history")
    let replayed = await app.refresh()
    try require(replayed.history == recovered.history, "replaying an accepted quantity does not duplicate history")
}

private func malformedBatchIsolation(_ disk: LocalStore) async throws {
    let target = makeSample("stored", end: now.addingTimeInterval(-30))
    let nonfinite = Sample(id: "nonfinite", metric: .sdnn, value: 20, unit: Metric.sdnn.unit,
                           start: Date(timeIntervalSince1970: -.infinity), end: target.end, observedAt: now)
    let heart = makeSample("valid-heart", .heartRate, value: 72, end: target.end)
    let oldCursor = Cursor(data: Data([1]), lowerBound: now)
    let invalidCursor = Cursor(data: Data([2]), lowerBound: now)
    let provider = SequenceProvider([
        [.sdnn: Batch(.observed, samples: [target], cursor: oldCursor, latestID: target.id)],
        [.sdnn: Batch(.observed, samples: [nonfinite], removed: [target.id], cursor: invalidCursor, latestID: nonfinite.id),
         .heartRate: Batch(.observed, samples: [heart], latestID: heart.id)],
    ])
    let app = service(provider, disk)
    _ = await app.refresh()
    let view = await app.refresh()
    let local = try disk.load()
    try require(!view.storageFailed && view.current.reason == .queryUnavailable, "invalid SDNN batch is isolated")
    try require(view.heartRate?.value == 72 && local.samples[heart.id] != nil, "valid type commits independently")
    try require(local.samples[target.id] != nil && local.samples[nonfinite.id] == nil, "failed type data is unchanged")
    try require(local.signals[.sdnn]?.cursor == oldCursor, "failed type anchor does not advance")
}


/// ADR-009 plan D, docs/30. Pure counting of how many SDNN samples have a heart-rate sample before or during them
/// and what motion context those heart-rate samples carry. A diagnostic only: it never feeds an assessment.
private func sdnnContextEvidence(_: LocalStore) async throws {
    let calendar = utc()
    func sdnn(_ minute: Int, hour: Int = 9, day: Int = 7, os: String = "27.0.1", model: String = "Watch7,1") -> EvidenceSDNN {
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
        return EvidenceSDNN(start: start, end: start.addingTimeInterval(60), osVersion: os, deviceModel: model)
    }
    func heart(_ minute: Int, _ motion: EvidenceMotion, hour: Int = 9, day: Int = 7) -> EvidenceHeartSample {
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
        return EvidenceHeartSample(start: start, motion: motion)
    }

    // Nothing at all.
    let empty = SDNNContextEvidence.summarize(sdnn: [], heart: [], calendar: calendar)
    try require(empty.total == 0 && empty.withHeartSample == 0 && empty.noHeartSample == 0, "an empty input counts nothing")

    let samples = [sdnn(0), sdnn(10), sdnn(20), sdnn(30), sdnn(40)]
    let heartSamples = [
        heart(54, .sedentary, hour: 8),    // 08:54 is more than five minutes before 09:00, so 09:00 stays without a heart sample
        heart(8, .sedentary),              // 09:08 is within five minutes before 09:10: sedentary only
        heart(17, .sedentary), heart(19, .active),   // 09:20 sample has an active neighbour
        heart(28, .notSet),                // 09:30 sample has only a notSet neighbour
    ]
    let summary = SDNNContextEvidence.summarize(sdnn: samples, heart: heartSamples, calendar: calendar)
    try require(summary.total == 5, "five SDNN samples")
    try require(summary.sedentaryOnly == 1, "09:10 has only a sedentary heart sample")
    try require(summary.anyActive == 1, "09:20 has an active heart sample, which wins over sedentary")
    try require(summary.notSetOnly == 1, "09:30 has only a notSet heart sample")
    try require(summary.noHeartSample == 2, "09:00 and 09:40 have no heart sample in the window")
    try require(summary.withHeartSample == 3, "three samples have at least one heart sample")
    try require(summary.sedentaryAndNotSet == 0, "no sample mixes sedentary with notSet here")

    // A heart sample after the SDNN window ends does not count; one inside the sample's own minute does.
    let after = SDNNContextEvidence.summarize(sdnn: [sdnn(0)], heart: [heart(5, .sedentary)], calendar: calendar)
    try require(after.noHeartSample == 1, "a heart sample that starts after the SDNN window is ignored")
    let inside = SDNNContextEvidence.summarize(sdnn: [sdnn(0)], heart: [heart(0, .sedentary)], calendar: calendar)
    try require(inside.sedentaryOnly == 1, "a heart sample inside the SDNN minute counts")

    // Sedentary and notSet together, no active.
    let mixed = SDNNContextEvidence.summarize(sdnn: [sdnn(0)], heart: [heart(58, .notSet, hour: 8), heart(0, .sedentary)], calendar: calendar)
    try require(mixed.sedentaryAndNotSet == 1, "sedentary plus notSet without active is its own class")

    // Hour, day and version breakdowns.
    let spread = SDNNContextEvidence.summarize(
        sdnn: [sdnn(0, hour: 3), sdnn(5, hour: 3), sdnn(0, hour: 14, day: 8, os: "27.1", model: "Watch7,2")],
        heart: [], calendar: calendar)
    try require(spread.byHour[3] == 2 && spread.byHour[14] == 1 && spread.byHour.count == 24, "hour-of-day histogram")
    try require(spread.byDay.count == 2 && spread.byDay.values.sorted() == [1, 2], "per-day counts")
    try require(spread.byOSVersion["27.0.1"] == 2 && spread.byOSVersion["27.1"] == 1, "counts per OS version")
    try require(spread.byDeviceModel["Watch7,1"] == 2 && spread.byDeviceModel["Watch7,2"] == 1, "counts per device model")

    // The result carries only counts: no timestamps, ids or values leave the summary.
    let mirror = Mirror(reflecting: summary).children.map { $0.label ?? "" }
    try require(!mirror.contains(where: { ["samples", "values", "ids", "timestamps"].contains($0) }),
                "the summary holds counts only")
}


/// TC-040, BR-22, docs/31. The reading guide teaches how to read a number; it never judges one.
private func readingGuide(_: LocalStore) async throws {
    let banned = ["正常", "異常", "健康的", "不健康", "分數", "壓力大", "要注意", "別擔心", "放輕鬆", "偏高", "偏低", "危險", "這次", "%"]
    for topic in ReadingGuide.Topic.allCases {
        let entry = ReadingGuide.entry(topic)
        let body = [entry.whatItIs, entry.howToRead, entry.influences ?? ""].joined()
        try require(!entry.title.isEmpty && !entry.whatItIs.isEmpty && !entry.howToRead.isEmpty, "\(topic) has what it is and how to read")
        for word in banned { try require(!body.contains(word) && !entry.title.contains(word), "\(topic) avoids \(word)") }
        try require(body.rangeOfCharacter(from: .decimalDigits) == nil, "\(topic) gives no number or range")
        for source in entry.sources {
            try require(ReadingGuide.sources.contains(source) && !source.title.isEmpty, "\(topic) cites a listed source by name")
        }
    }
    for topic in [ReadingGuide.Topic.hrv, .restingHeartRate, .respiratoryRate, .oxygenSaturation] {
        let entry = ReadingGuide.entry(topic)
        try require(entry.influences != nil && !entry.sources.isEmpty, "\(topic) names what can affect it, with sources")
    }
    try require(Set(ReadingGuide.entry(.hrv).sources.map(\.id)) == ["S1", "S2"], "HRV cites the review and Apple's vitals page")
    try require(ReadingGuide.entry(.oxygenSaturation).sources.map(\.id) == ["S3"], "blood oxygen cites Apple's Blood Oxygen page")
    try require(ReadingGuide.entry(.hrv).howToRead.contains("不一定比較好"), "HRV says higher is not always better")
    try require(ReadingGuide.entry(.gauge).howToRead.contains("不代表好或壞"), "the gauge says position is not good or bad")
    try require(ReadingGuide.entry(.respiratoryRate).howToRead.contains("昨晚"), "respiration says the latest value is often last night (BR-11)")
    // ADR-013 (2026-12-13). HealthKit never says whether reading was denied, so the card names both causes of 暫無資料.
    try require(ReadingGuide.entry(.sleep).howToRead.contains("沒有允許讀取睡眠"), "sleep card names the permission case")
    try require(ReadingGuide.reminder.contains("不是醫療檢測") && ReadingGuide.reminder.contains("醫師"), "the shared reminder")
    try require(Set(ReadingGuide.sources.map(\.id)) == ["S1", "S2", "S3"], "three verified sources")
}


/// TC-025, BR-25, DC-12. Feelings are the person's own 1–5 entries with fixed tags, kept apart from HRV.
private func feelingLog(_ disk: LocalStore) async throws {
    let start = Date(timeIntervalSince1970: 1_788_700_000)
    try require(FeelingEntry(recordedAt: start, level: 0) == nil && FeelingEntry(recordedAt: start, level: 6) == nil, "level outside 1–5 is refused")
    try require(FeelingEntry(recordedAt: start, level: 1) != nil && FeelingEntry(recordedAt: start, level: 5) != nil, "1 and 5 are valid")
    let bad = Data(#"{"id":"6F0A9B1E-2F43-4D8B-9A0C-111111111111","recordedAt":0,"level":9,"tags":[],"version":1}"#.utf8)
    try require((try? JSONDecoder().decode(FeelingEntry.self, from: bad)) == nil, "a stored level outside 1–5 is refused")
    let unknown = Data(#"{"id":"6F0A9B1E-2F43-4D8B-9A0C-111111111111","recordedAt":0,"level":3,"tags":["diagnosis"],"version":1}"#.utf8)
    try require((try? JSONDecoder().decode(FeelingEntry.self, from: unknown)) == nil, "a tag outside the fixed list is refused")
    try require(FeelingTag.allCases.count == 12 && Set(FeelingTag.allCases.map(\.group)).count == 4, "twelve tags in four groups")

    let directory = disk.directory.appendingPathComponent("feelings")
    let log = FeelingLog(store: LocalFeelingStore(directory: directory))
    guard let first = try await log.record(level: 4, at: start),
          let second = try await log.record(level: 2, at: start.addingTimeInterval(3_600)) else {
        throw Failure(description: "recording failed")
    }
    try await log.setTags([.meeting, .poorSleep], for: first.id)
    let reopened = FeelingLog(store: LocalFeelingStore(directory: directory))
    let stored = try await reopened.entries()
    try require(stored.count == 2 && stored.first?.tags == [.meeting, .poorSleep], "entries and tags survive a reopen")
    try require(try await reopened.entries(from: start.addingTimeInterval(1), to: start.addingTimeInterval(7_200)).map(\.id) == [second.id], "range query")
    // BR-25 (2026-12-13). Editing changes the same entry; its time and id stay.
    guard let edited = try await reopened.updateLevel(5, for: second.id) else { throw Failure(description: "edit failed") }
    try require(edited.id == second.id && edited.level == 5 && edited.recordedAt == second.recordedAt, "edit keeps the entry and its time")
    try require(try await reopened.entries().count == 2, "editing does not add an entry")
    try require(try await reopened.updateLevel(0, for: second.id) == nil, "an invalid edit is refused")
    try require(try await reopened.entries().last?.level == 5, "a refused edit changes nothing")
    // BR-25. The 3-minute cooldown is measured from the latest entry.
    try require(FeelingCooldown.seconds == 180, "cooldown is three minutes")
    try require(FeelingCooldown.isActive(latest: start, now: start.addingTimeInterval(179)), "179 s is still cooling down")
    try require(!FeelingCooldown.isActive(latest: start, now: start.addingTimeInterval(180)), "180 s ends the cooldown")
    try require(!FeelingCooldown.isActive(latest: nil, now: start), "no entry, no cooldown")
    try require(!FeelingCooldown.isActive(latest: start.addingTimeInterval(60), now: start), "an entry in the future does not lock input")
    try await reopened.delete(first.id)
    try require(try await reopened.entries().map(\.id) == [second.id], "one entry can be deleted")
    try await reopened.clear()
    try require(try await FeelingLog(store: LocalFeelingStore(directory: directory)).entries().isEmpty, "clear removes every entry")
    try require(try await reopened.record(level: 7, at: start) == nil, "recording an invalid level stores nothing")
    try require(try await reopened.entries().isEmpty, "nothing was stored for the invalid level")
}


/// TC-041, BR-26, DC-13 (ADR-013). Last night's sleep: Apple Watch only, 18:00 the day before to 12:00 today,
/// asleep stages only, overlaps merged, start to end shown; nothing judged.
private func lastNightSleep(_: LocalStore) async throws {
    let calendar = utc()
    func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }
    func seg(_ a: Date, _ b: Date, _ stage: SleepStage, watch: Bool = true) -> SleepSegment {
        SleepSegment(start: a, end: b, stage: stage, fromWatch: watch)
    }
    let now = at(13, 9)
    let segments = [
        seg(at(12, 23, 30), at(13, 6, 45), .inBed),                 // in bed: not counted
        seg(at(12, 23, 52), at(13, 1, 10), .asleep),
        seg(at(13, 1, 0), at(13, 3, 20), .asleep),                  // overlaps the previous one by 10 min
        seg(at(13, 3, 20), at(13, 3, 28), .awake),                  // awake: not counted
        seg(at(13, 3, 28), at(13, 6, 30), .asleep),
        seg(at(13, 2, 0), at(13, 5, 0), .asleep, watch: false),     // iPhone or another app: ignored
        seg(at(12, 14, 0), at(12, 15, 0), .asleep),                 // yesterday's nap, before 18:00: outside
        seg(at(13, 13, 0), at(13, 13, 30), .asleep),                // after 12:00 today: outside
    ]
    guard let night = SleepNight.lastNight(segments, asOf: now, calendar: calendar) else {
        throw Failure(description: "no night found")
    }
    // 23:52–03:20 merged (3 h 28 m) + 03:28–06:30 (3 h 2 m) = 6 h 30 m.
    try require(night.asleep == 6 * 3_600 + 30 * 60, "asleep total \(night.asleep)")
    try require(night.start == at(12, 23, 52) && night.end == at(13, 6, 30), "start and end")
    try require(SleepNight.lastNight([seg(at(12, 23, 0), at(13, 6, 0), .inBed)], asOf: now, calendar: calendar) == nil,
                "in bed only is no sleep")
    try require(SleepNight.lastNight([seg(at(12, 23, 0), at(13, 6, 0), .asleep, watch: false)], asOf: now, calendar: calendar) == nil,
                "only non-Watch records is no sleep")
    try require(SleepNight.lastNight([], asOf: now, calendar: calendar) == nil, "nothing is none")
    // Segments crossing the window edges are clipped to it.
    let clipped = SleepNight.lastNight([seg(at(12, 17, 0), at(12, 19, 0), .asleep), seg(at(13, 11, 0), at(13, 13, 0), .asleep)],
                                       asOf: now, calendar: calendar)
    try require(clipped?.asleep == 2 * 3_600, "clipped to 18:00–12:00: \(String(describing: clipped?.asleep))")
    // Display: a duration and a span, never a score or a judgement; none says 暫無資料.
    let shown = SleepDisplay.text(night, now: now, calendar: calendar)
    try require(shown.value == "6 小時 30 分", shown.value)
    try require(shown.detail?.contains("–") == true, shown.detail ?? "")
    try require(SleepDisplay.text(nil, now: now, calendar: calendar).value == "暫無資料", "none is 暫無資料")
    for word in ["分數", "好", "不足", "建議", "正常", "比平常"] {
        try require(!shown.value.contains(word) && !(shown.detail ?? "").contains(word), "no \(word)")
    }
}


/// TC-042, BR-27, DC-14 (ADR-014). Today's 0–24 h chart: heart rate as 5-minute averages broken at gaps over
/// 15 minutes, HRV as today's points only. Display rules; nothing feeds the assessment.
private func todayDayChart(_ disk: LocalStore) async throws {
    let calendar = utc()
    let day = calendar.date(from: DateComponents(year: 2026, month: 12, day: 13))!
    func at(_ h: Int, _ m: Int) -> Date { day.addingTimeInterval(TimeInterval(h * 3_600 + m * 60)) }
    let asOf = at(15, 30)
    let heart = [
        TimedValue(time: at(23, 0).addingTimeInterval(-86_400), value: 50),   // yesterday: out
        TimedValue(time: at(0, 1), value: 60), TimedValue(time: at(0, 3), value: 70),   // one bucket: 65
        TimedValue(time: at(0, 6), value: 80),                                          // next bucket
        TimedValue(time: at(0, 30), value: 90),                                         // 25 min later: new segment
        TimedValue(time: at(1, 0), value: .nan), TimedValue(time: at(1, 1), value: -3), // invalid: out
        TimedValue(time: at(16, 0), value: 100),                                        // after now: out
    ]
    let line = DayChart.heartLine(heart, dayStart: day, asOf: asOf)
    try require(line.count == 3, "three buckets, got \(line.count)")
    try require(line[0].value == 65 && line[1].value == 80 && line[2].value == 90, "bucket averages \(line.map(\.value))")
    try require(line[0].segment == line[1].segment && line[2].segment == line[1].segment + 1, "a gap over 15 minutes breaks the line")
    try require(line.allSatisfy { $0.time >= day && $0.time <= asOf }, "only today up to now")

    let profile = Profile(source: "test", protocolID: "Watch", context: .rest, durationGroup: "unclassified")
    func sdnn(_ id: String, _ end: Date, _ value: Double) -> Sample {
        Sample(id: id, metric: .sdnn, value: value, unit: "ms", start: end.addingTimeInterval(-60), end: end, observedAt: end, profile: profile)
    }
    let points = DayChart.hrvPoints([sdnn("a", at(3, 0), 52), sdnn("b", at(9, 0), 38), sdnn("c", day.addingTimeInterval(-600), 40),
                                     sdnn("d", at(16, 0), 41)], dayStart: day, asOf: asOf)
    try require(points.map(\.value) == [52, 38], "only today's HRV up to now, in time order")

    // Through the service: the synthetic provider gives a line; pausing hides the chart.
    let live = service(MockHealthDataProvider(calendar: utc()), disk)
    let shown = await live.refresh()
    try require(!shown.dayChart.heart.isEmpty, "the synthetic heart-rate line reaches the dashboard")
    let paused = await live.setPaused(true)
    try require(paused.dayChart.heart.isEmpty && paused.dayChart.hrv.isEmpty, "paused hides the day chart")
}

private let checks: [(String, (LocalStore) async throws -> Void)] = [
    ("Mock flow, persisted history, and closed score", offlineFlow),
    ("TC-026-D synthetic companion payload", watchDemoPayload),
    ("TC-010-G range gauge", rangeGauge),
    ("TC-019-G display time", displayTime),
    ("TC-011-R freshness wording", freshnessWording),
    ("TC-036 daily steps", dailySteps),
    ("TC-037/038 respiration and blood oxygen", vitals),
    ("TC-037/038 vitals display", vitalsDisplay),
    ("TC-036 steps display", stepsDisplay),
    ("Missing, stale, malformed, active and failed health queries", abnormalPaths),
    ("Baseline isolation and seven local calendar days", baselinesAndCalendar),
    ("Per-signal retry with tombstone and historical withdrawal", partialSyncAndDeletion),
    ("Atomic revision, retry, pause, clear and reopen", rollbackAndClear),
    ("Clear invalidates a suspended provider read", inFlightClear),
    ("Corrupt local state can be explicitly cleared", corruptStore),
    ("Observation arriving between request and completion", inFlightMeasurement),
    ("Reobservation recovers a future-dated input", futureObservationRecovery),
    ("Malformed timestamps cannot advance a type cursor", malformedBatchIsolation),
    ("ADR-009: SDNN context evidence counts only", sdnnContextEvidence),
    ("TC-040: the reading guide teaches without judging", readingGuide),
    ("TC-025: feelings are stored apart, validated and clearable", feelingLog),
    ("TC-041: last night sleep is summed from Watch records only", lastNightSleep),
    ("TC-042: today 0–24 h chart buckets heart rate and keeps HRV points", todayDayChart),
]

let base = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? NSTemporaryDirectory(), isDirectory: true)
    .appendingPathComponent("StressMonitor-MVPChecks-\(UUID().uuidString)", isDirectory: true)
var failures = 0
for (index, check) in checks.enumerated() {
    do {
        try await check.1(LocalStore(directory: base.appendingPathComponent(String(index))))
        print("PASS \(check.0)")
    } catch {
        failures += 1
        print("FAIL \(check.0): \(error)")
    }
}
if FileManager.default.fileExists(atPath: base.path) {
    try FileManager.default.removeItem(at: base)
}
print("\(checks.count - failures)/\(checks.count) MVP integration checks passed")
if failures > 0 { exit(1) }
