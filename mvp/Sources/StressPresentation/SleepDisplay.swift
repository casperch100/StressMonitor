import Foundation
import StressDomain

/// RQ-041, BR-26. "6 小時 30 分" and "23:52 – 06:30"; no score, no judgement, no comparison. None is 暫無資料.
public enum SleepDisplay {
    public static func text(_ night: SleepNight?, now: Date, calendar: Calendar = .current) -> (value: String, detail: String?) {
        guard let night, night.asleep > 0 else { return (String(localized: "暫無資料"), nil) }
        let minutes = Int((night.asleep / 60).rounded())
        let hours = minutes / 60, rest = minutes % 60
        let value = hours > 0 ? "\(hours) \(String(localized: "小時")) \(rest) \(String(localized: "分"))" : "\(rest) \(String(localized: "分"))"
        return (value, "\(clock(night.start, calendar)) – \(clock(night.end, calendar))")
    }

    private static func clock(_ date: Date, _ calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }
}
