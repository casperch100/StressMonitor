import Foundation

/// RQ-005, RQ-006. Validates one series and retains only an in-memory summary.
public struct HeartbeatAccumulator {
    public enum Issue: Error, Equatable {
        case invalidOffset, countMismatch, alreadyTerminated
    }

    private let expected: Int
    private let duration: TimeInterval
    private var previous: TimeInterval?
    private var segmentStart: TimeInterval?
    private var longest: TimeInterval = 0
    private var beats = 0
    private var gaps = 0
    private var terminated = false

    public init(expected: Int, duration: TimeInterval) {
        self.expected = expected
        self.duration = duration
    }

    public mutating func receive(offset: TimeInterval, gap: Bool, done: Bool) throws -> SeriesEvidence? {
        guard !terminated else { throw Issue.alreadyTerminated }
        guard offset.isFinite, duration.isFinite, offset >= 0, offset <= duration,
              previous.map({ $0 < offset }) ?? true else {
            terminated = true
            throw Issue.invalidOffset
        }

        beats += 1
        guard beats <= expected, done == (beats == expected) else {
            terminated = true
            throw Issue.countMismatch
        }
        if gap { gaps += 1 }
        if gap || segmentStart == nil { segmentStart = offset }
        if let segmentStart { longest = max(longest, offset - segmentStart) }
        previous = offset
        if !done { return nil }

        terminated = true
        return SeriesEvidence(beats: beats, gapCount: gaps, longestSegment: longest)
    }
}
