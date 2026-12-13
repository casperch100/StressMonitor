import Foundation
import StressDomain

/// RQ-025, BR-25. The words around a feeling: only the two ends of the scale are named, and nothing judges.
public enum FeelingText {
    public static let lowEnd = String(localized: "很輕鬆")
    public static let highEnd = String(localized: "壓力很大")

    public static func title(_ group: FeelingTag.Group) -> String {
        switch group {
        case .work: String(localized: "工作")
        case .routine: String(localized: "作息")
        case .body: String(localized: "身體")
        case .mood: String(localized: "心情")
        }
    }

    public static func title(_ tag: FeelingTag) -> String {
        switch tag {
        case .meeting: String(localized: "開會")
        case .deadline: String(localized: "趕截止")
        case .conflict: String(localized: "衝突")
        case .poorSleep: String(localized: "沒睡好")
        case .exercise: String(localized: "運動")
        case .caffeine: String(localized: "咖啡")
        case .alcohol: String(localized: "喝酒")
        case .illness: String(localized: "生病")
        case .medication: String(localized: "吃藥")
        case .anxious: String(localized: "焦慮")
        case .irritable: String(localized: "煩躁")
        case .tired: String(localized: "很累")
        }
    }

    /// "感受 4 · 今天 下午 3:10", also the accessibility text of a mark on the trend chart.
    public static func entry(_ entry: FeelingEntry, now: Date) -> String {
        "\(String(localized: "感受")) \(entry.level) · \(DisplayTime.text(entry.recordedAt, now: now))"
    }

    /// BR-25. The folded line: "今天 下午 4:08 記下了 4 · 開會、沒睡好".
    public static func summary(_ entry: FeelingEntry, now: Date) -> String {
        let tags = FeelingTag.allCases.filter { entry.tags.contains($0) }.map { title($0) }
        let head = "\(DisplayTime.text(entry.recordedAt, now: now)) \(String(localized: "記下了")) \(entry.level)"
        return tags.isEmpty ? head : head + " · " + tags.joined(separator: "、")
    }
}
