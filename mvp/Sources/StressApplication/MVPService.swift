import Foundation
import StressDomain

public enum Access: Sendable { case completed, failed, unsupported, cancelled }

public struct Cursor: Codable, Equatable, Sendable {
    public let data: Data
    public let lowerBound: Date
    public init(data: Data, lowerBound: Date) { self.data = data; self.lowerBound = lowerBound }
}

public struct Batch: Sendable {
    public let availability: Availability
    public let samples: [Sample]
    public let removed: Set<String>
    public let cursor: Cursor?
    public let latestID: String?
    public let series: SeriesEvidence?

    public init(_ availability: Availability, samples: [Sample] = [], removed: Set<String> = [],
                cursor: Cursor? = nil, latestID: String? = nil, series: SeriesEvidence? = nil) {
        self.availability = availability
        self.samples = samples
        self.removed = removed
        self.cursor = cursor
        self.latestID = latestID
        self.series = series
    }
}

/// BR-14, BR-16. Where the provider's samples come from. Only the isolated synthetic provider declares
/// `.synthetic`; any provider that does not declare it is treated as real health data.
public enum DataProvenance: String, Codable, Sendable {
    case synthetic, health
}

/// DC-11 / BR-20. Today's step count so far. Never an input to the assessment and never zero by default:
/// `none` means there is no visible statistic, `count(0)` means a statistic exists and is zero.
/// DC-13 (ADR-013). Last night's sleep, or none. Never stored in the snapshot.
public enum SleepReading: Equatable, Sendable {
    case none
    case night(SleepNight)
}

public enum StepsReading: Equatable, Sendable {
    case none
    case count(Int, asOf: Date)
}

public protocol HealthDataProvider: Sendable {
    var provenance: DataProvenance { get }
    func authorize() async -> Access
    func read(since: Date, asOf: Date, cursors: [Metric: Cursor]) async -> [Metric: Batch]
    func dailySteps(dayStart: Date, asOf: Date) async -> StepsReading
    func lastNightSleep(asOf: Date, calendar: Calendar) async -> SleepReading
    func todayHeartRate(dayStart: Date, asOf: Date) async -> [TimedValue]
}

public extension HealthDataProvider {
    var provenance: DataProvenance { .health }
    /// A provider that does not read steps reports none.
    func dailySteps(dayStart: Date, asOf: Date) async -> StepsReading { .none }
    /// A provider that does not read sleep reports none.
    func lastNightSleep(asOf: Date, calendar: Calendar) async -> SleepReading { .none }
    /// A provider that does not read today's heart rate reports none.
    func todayHeartRate(dayStart: Date, asOf: Date) async -> [TimedValue] { [] }
}

public struct SignalState: Codable, Sendable {
    public var availability: Availability
    public var latestID: String?
    public var cursor: Cursor?
    public var series: SeriesEvidence?
    public var checkedAt: Date?
}

public struct Snapshot: Codable, Sendable {
    public private(set) var schema = 1
    public var revision = 0
    public var paused = false
    public var samples: [String: Sample] = [:]
    public var assessments: [Assessment] = []
    public var signals: [Metric: SignalState] = [:]
    public var lastSuccessfulSyncAt: Date?
    public init() {}
}

public protocol SnapshotStore: Sendable {
    func load() throws -> Snapshot
    func save(_ snapshot: Snapshot) throws
}

public struct Dashboard: Sendable {
    public let current: Assessment
    public let signals: [Metric: SignalState]
    public let heartRate: Sample?
    public let restingHeartRate: Sample?
    public let respiratoryRate: Sample?
    public let oxygenSaturation: Sample?
    public let days: [TrendDay]
    public let history: [Assessment]
    public let lastSuccessfulSyncAt: Date?
    public let paused: Bool
    public let storageFailed: Bool
    public let revision: Int
    public let provenance: DataProvenance
    public let steps: StepsReading
    /// BR-26. Hidden while paused.
    public let sleep: SleepReading
    /// BR-27. Empty while paused.
    public let dayChart: DayChartData
}

public actor MVPService {
    private let provider: any HealthDataProvider
    private let store: any SnapshotStore
    private let policy: ResearchPolicy?
    private let provenance: DataProvenance
    private let clock: @Sendable () -> Date
    private let calendar: @Sendable () -> Calendar
    private var state: Snapshot?
    private var storageFailed = false
    private var refreshing = false
    private var steps: StepsReading = .none
    private var sleep: SleepReading = .none
    private var todayHeart: [TimedValue] = []

    public init(provider: any HealthDataProvider, store: any SnapshotStore, policy: ResearchPolicy?,
                clock: @escaping @Sendable () -> Date = { Date() },
                calendar: @escaping @Sendable () -> Calendar = {
                    var calendar = Calendar(identifier: .gregorian)
                    calendar.timeZone = .autoupdatingCurrent
                    return calendar
                }) {
        self.provider = provider
        self.store = store
        self.policy = policy
        self.provenance = provider.provenance
        self.clock = clock
        self.calendar = calendar
    }

    public func authorize() async -> Access {
        guard let snapshot = load(), !snapshot.paused else { return .failed }
        return await provider.authorize()
    }

    public func refresh() async -> Dashboard {
        guard !refreshing, let snapshot = load(), !snapshot.paused else { return dashboard() }
        refreshing = true
        defer { refreshing = false }
        let asOf = clock()
        let grouping = calendar()
        // Query coverage is an engineering limit. Comparison settings are defined separately.
        guard let since = grouping.date(byAdding: .day, value: -35, to: asOf) else { return dashboard() }
        let cursors = snapshot.signals.compactMapValues(\.cursor)
        let batches = await provider.read(since: since, asOf: asOf, cursors: cursors)
        // BR-20. Steps are read live for the current local day and are not part of the snapshot.
        let reading = await provider.dailySteps(dayStart: grouping.startOfDay(for: asOf), asOf: asOf)
        // BR-26. Last night's sleep is read live too and is never stored.
        let night = await provider.lastNightSleep(asOf: asOf, calendar: grouping)
        // BR-27. Today's heart rate is read live for the 0–24 h chart and is never stored.
        let heartToday = await provider.todayHeartRate(dayStart: grouping.startOfDay(for: asOf), asOf: asOf)
        // BR-14, BR-17. A pause or clear during a query invalidates the in-flight result.
        guard !Task.isCancelled, state?.revision == snapshot.revision, state?.paused == false else { return dashboard() }
        if case .count(let count, _) = reading, count < 0 { steps = .none } else { steps = reading }
        sleep = night
        todayHeart = heartToday

        let completedAt = clock()
        var next = snapshot
        next.revision += 1
        var success = false
        var rebuildHistory = false
        var deletions: Set<String> = []
        for metric in Metric.allCases {
            let batch = batches[metric] ?? Batch(.unavailable)
            var signal = next.signals[metric] ?? SignalState(availability: .unknown)
            signal.checkedAt = completedAt
            signal.availability = batch.availability

            if batch.availability == .unavailable || batch.availability == .sourceUnavailable || batch.availability == .unknown {
                next.signals[metric] = signal
                continue
            }
            guard batch.samples.allSatisfy({ $0.metric == metric && $0.hasFiniteTimestamps }) else {
                signal.availability = .unavailable
                next.signals[metric] = signal
                continue
            }
            let oldCursor = signal.cursor
            let removed = Set(batch.removed.filter { next.samples[$0]?.metric == metric })
            for id in removed { next.samples.removeValue(forKey: id) }
            deletions.formUnion(removed)

            for sample in batch.samples where metric != .heartbeatSeries && !removed.contains(sample.id) {
                if let prior = next.samples[sample.id], !canReobserve(sample, replacing: prior, at: completedAt) {
                    continue
                }
                next.samples[sample.id] = sample
                if metric == .sdnn { rebuildHistory = true }
            }
            if metric == .sdnn, !removed.isEmpty { rebuildHistory = true }
            if (metric == .heartRate || metric == .restingHeartRate || metric == .respiratoryRate || metric == .oxygenSaturation),
               let latest = batch.latestID {
                next.samples = next.samples.filter { $0.value.metric != metric || $0.key == latest }
            }
            signal.cursor = batch.cursor ?? oldCursor
            if batch.availability != .noChanges || batch.latestID != nil { signal.latestID = batch.latestID }
            if let evidence = batch.series {
                if let previous = signal.series, let id = evidence.sampleID, previous.sampleID == id {
                    signal.series = SeriesEvidence(
                        beats: evidence.beats, gapCount: evidence.gapCount, longestSegment: evidence.longestSegment,
                        sampleID: id, measuredAt: evidence.measuredAt, observedAt: previous.observedAt ?? evidence.observedAt
                    )
                } else {
                    signal.series = evidence
                }
            } else if batch.availability != .noChanges {
                signal.series = nil
            }
            next.signals[metric] = signal
            success = true
        }

        if !deletions.isEmpty {
            next.assessments.removeAll { !$0.evidence.allSatisfy { !deletions.contains($0) } }
        }
        if rebuildHistory {
            let samples = next.samples.values.filter { $0.metric == .sdnn }
            var lastByID: [String: Assessment] = [:]
            for item in next.assessments {
                if let id = item.sampleID { lastByID[id] = item }
            }
            for sample in samples.sorted(by: Analysis.byMeasurement) where sample.end <= completedAt {
                let assessment = Analysis.assess(sample, history: samples, asOf: completedAt, knownBy: completedAt,
                                                calendar: grouping, policy: policy, availability: .observed,
                                                historical: true)
                if lastByID[sample.id]?.hasSameEvidence(as: assessment) != true {
                    next.assessments.append(assessment)
                }
            }
        }
        if success { next.lastSuccessfulSyncAt = completedAt }
        commit(next)
        return dashboard()
    }

    public func setPaused(_ paused: Bool) -> Dashboard {
        guard var next = load(), next.paused != paused else { return dashboard() }
        next.revision += 1
        next.paused = paused
        if paused { steps = .none; sleep = .none; todayHeart = [] }
        commit(next)
        return dashboard()
    }

    public func clear() -> Dashboard {
        var next = Snapshot()
        next.revision = (load()?.revision ?? 0) + 1
        next.paused = true
        steps = .none
        sleep = .none
        todayHeart = []
        commit(next)
        return dashboard()
    }

    public func dashboard() -> Dashboard {
        let snapshot = load() ?? Snapshot()
        let asOf = clock()
        let grouping = calendar()
        let sdnn = snapshot.signals[.sdnn]
        let target = sdnn?.latestID.flatMap { snapshot.samples[$0] }

        func visible(_ metric: Metric) -> Sample? {
            guard let signal = snapshot.signals[metric],
                  signal.availability == .observed || signal.availability == .noChanges,
                  let id = signal.latestID, let sample = snapshot.samples[id], sample.metric == metric,
                  sample.isValid(at: asOf) else { return nil }
            return sample
        }
        let values = Array(snapshot.samples.values)
        let days = Trends.days(in: values, count: 7, asOf: asOf, calendar: grouping)
        let start = days.first?.date ?? asOf
        let history = snapshot.assessments.filter { item in
            guard let measured = item.measuredAt else { return false }
            return measured >= start && measured <= asOf
        }.sorted { ($0.measuredAt ?? .distantPast, $0.calculatedAt, $0.id) > ($1.measuredAt ?? .distantPast, $1.calculatedAt, $1.id) }
        return Dashboard(
            current: Analysis.assess(target, history: values, asOf: asOf, knownBy: asOf,
                                    calendar: grouping, policy: policy, availability: sdnn?.availability ?? .unknown,
                                    paused: snapshot.paused, storageFailed: storageFailed),
            signals: snapshot.signals, heartRate: visible(.heartRate), restingHeartRate: visible(.restingHeartRate),
            // BR-21. Paused hides them; they are never an input to the assessment.
            respiratoryRate: snapshot.paused ? nil : visible(.respiratoryRate),
            oxygenSaturation: snapshot.paused ? nil : visible(.oxygenSaturation),
            days: days, history: history, lastSuccessfulSyncAt: snapshot.lastSuccessfulSyncAt,
            paused: snapshot.paused, storageFailed: storageFailed, revision: snapshot.revision,
            provenance: provenance, steps: visibleSteps(paused: snapshot.paused, asOf: asOf, calendar: grouping),
            sleep: snapshot.paused ? .none : sleep,
            dayChart: snapshot.paused ? .empty : DayChartData(
                heart: DayChart.heartLine(todayHeart, dayStart: grouping.startOfDay(for: asOf), asOf: asOf),
                hrv: DayChart.hrvPoints(values, dayStart: grouping.startOfDay(for: asOf), asOf: asOf))
        )
    }

    /// BR-20. Paused hides steps, and a count from an earlier day is never shown.
    private func visibleSteps(paused: Bool, asOf: Date, calendar: Calendar) -> StepsReading {
        guard !paused, case .count(_, let at) = steps, calendar.isDate(at, inSameDayAs: asOf) else { return .none }
        return steps
    }

    // RQ-006, RQ-011 and an immutable sample identity. Only an invalid early sighting may recover.
    private func canReobserve(_ sample: Sample, replacing prior: Sample, at time: Date) -> Bool {
        prior.observedAt < prior.end && sample.isValid(at: time) &&
        sample.metric == prior.metric && sample.value == prior.value && sample.unit == prior.unit &&
        sample.start == prior.start && sample.end == prior.end && sample.profile == prior.profile
    }

    private func load() -> Snapshot? {
        if let state { return state }
        do {
            let loaded = try store.load()
            state = loaded
            storageFailed = false
            return loaded
        } catch {
            storageFailed = true
            return nil
        }
    }

    private func commit(_ next: Snapshot) {
        do {
            try store.save(next)
            state = next
            storageFailed = false
        } catch {
            storageFailed = true
        }
    }
}
