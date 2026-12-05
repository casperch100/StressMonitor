import Foundation

enum ProbeIssue: Error, Equatable, Sendable {
    case unavailableType
    case typeMismatch
    case unitMismatch
    case invalidQuantity
    case invalidTime
    case invalidBeat
    case incompleteSeries
    case queryFailed
    case cancelled
    case timedOut
}

struct QuantityObservation: Equatable {
    let id: UUID
    let kind: QuantityKind
    let value: Double
    let start: Date
    let end: Date
    let observedAt: Date
    let source: String?

    init(id: UUID, kind: QuantityKind, value: Double, start: Date, end: Date, observedAt: Date, source: String?) throws {
        guard value.isFinite, value >= 0, kind == .sdnn || value > 0 else { throw ProbeIssue.invalidQuantity }
        guard [start, end, observedAt].allSatisfy({ $0.timeIntervalSinceReferenceDate.isFinite }),
              start <= end, end <= observedAt else { throw ProbeIssue.invalidTime }
        self.id = id
        self.kind = kind
        self.value = value
        self.start = start
        self.end = end
        self.observedAt = observedAt
        self.source = source
    }
}

enum MotionHint: Equatable {
    case unknown
    case active
    case sedentary
}

enum QueryScope {
    case fullSnapshot
    case incremental
}

enum ReadEvidence: Equatable {
    case observed
    case noVisibleSamples
    case noChanges
    case changesApplied
    case failed(ProbeIssue)
}

// RQ-003, RQ-004, RQ-006, RQ-015, RQ-016. Fixture ledger for one signal and one
// query scope at a time. Cursor tokens stand in for the platform's opaque anchors.
struct QuantityLedger {
    let kind: QuantityKind
    private(set) var observations: [UUID: QuantityObservation] = [:]
    private(set) var cursor: String?

    mutating func apply(
        _ result: Result<[QuantityObservation], ProbeIssue>,
        scope: QueryScope,
        removed: Set<UUID> = [],
        nextCursor: String? = nil
    ) -> ReadEvidence {
        switch result {
        case let .failure(issue):
            return .failed(issue)
        case let .success(rows):
            guard rows.allSatisfy({ $0.kind == kind }) else { return .failed(.typeMismatch) }
            if rows.isEmpty && removed.isEmpty {
                if scope == .fullSnapshot { return .noVisibleSamples }
                cursor = nextCursor ?? cursor
                return .noChanges
            }
            for row in rows {
                observations[row.id] = row
            }
            for id in removed {
                observations.removeValue(forKey: id)
            }
            cursor = nextCursor ?? cursor
            return scope == .incremental ? .changesApplied : .observed
        }
    }
}

enum HeartbeatEvent: Equatable, Sendable {
    case beat(offset: TimeInterval, precededByGap: Bool, done: Bool)
    case failed(ProbeIssue)
}

struct BeatSegment: Equatable {
    let intervalsMS: [Double]

    var durationSeconds: TimeInterval {
        intervalsMS.reduce(0, +) / 1_000
    }

    var adjacentPairCount: Int {
        max(0, intervalsMS.count - 1)
    }

    // SPK-05 math check for synthetic NN intervals. A Watch series is not assumed to be NN.
    var syntheticRMSSDMS: Double? {
        guard adjacentPairCount > 0 else { return nil }
        let squaredDifferences = zip(intervalsMS.dropFirst(), intervalsMS).reduce(0.0) { sum, pair in
            let delta = pair.0 - pair.1
            return sum + delta * delta
        }
        return (squaredDifferences / Double(adjacentPairCount)).squareRoot()
    }
}

struct HeartbeatEvidence: Equatable {
    let beatCount: Int
    let flaggedGapCount: Int
    let segments: [BeatSegment]
    var longestSegmentSeconds: TimeInterval? { segments.map(\.durationSeconds).max() }
}

enum HeartbeatProbe {
    // RQ-005, RQ-006 and BR-04. A terminal error supersedes partial beats.
    // The last successful native callback still carries a beat.
    static func collect(
        _ events: [HeartbeatEvent], expectedBeatCount: Int, duration: TimeInterval
    ) throws -> HeartbeatEvidence {
        guard duration.isFinite, duration >= 0 else { throw ProbeIssue.invalidTime }
        guard expectedBeatCount > 0 else { throw ProbeIssue.incompleteSeries }
        var beatCount = 0
        var flaggedGapCount = 0
        var previousOffset: TimeInterval?
        var intervals: [Double] = []
        var segments: [BeatSegment] = []

        for event in events {
            switch event {
            case let .failed(issue):
                throw issue
            case let .beat(offset, precededByGap, done):
                guard offset.isFinite, (0...duration).contains(offset),
                      previousOffset.map({ offset > $0 }) ?? true else { throw ProbeIssue.invalidBeat }

                beatCount += 1
                if precededByGap {
                    flaggedGapCount += 1
                    if !intervals.isEmpty { segments.append(BeatSegment(intervalsMS: intervals)) }
                    intervals = []
                } else if let previousOffset {
                    let milliseconds = (offset - previousOffset) * 1_000
                    guard milliseconds.isFinite else { throw ProbeIssue.invalidBeat }
                    intervals.append(milliseconds)
                }
                previousOffset = offset

                if done {
                    guard beatCount == expectedBeatCount else { throw ProbeIssue.incompleteSeries }
                    if !intervals.isEmpty { segments.append(BeatSegment(intervalsMS: intervals)) }
                    return HeartbeatEvidence(beatCount: beatCount, flaggedGapCount: flaggedGapCount, segments: segments)
                }
            }
        }
        throw ProbeIssue.incompleteSeries
    }
}
