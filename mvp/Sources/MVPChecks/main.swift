import Foundation
import StressApplication
import StressDomain
import StressInfrastructure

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

private let checks: [(String, (LocalStore) async throws -> Void)] = [
    ("Mock flow, persisted history, and closed score", offlineFlow),
    ("Missing, stale, malformed, active and failed health queries", abnormalPaths),
    ("Baseline isolation and seven local calendar days", baselinesAndCalendar),
    ("Per-signal retry with tombstone and historical withdrawal", partialSyncAndDeletion),
    ("Atomic revision, retry, pause, clear and reopen", rollbackAndClear),
    ("Clear invalidates a suspended provider read", inFlightClear),
    ("Corrupt local state can be explicitly cleared", corruptStore),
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
