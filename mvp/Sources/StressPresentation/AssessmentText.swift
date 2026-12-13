import Foundation
import StressDomain

// P3-8. Shared by the iPhone and Watch so the two summaries use the same wording.
// BR-11 (M11). Titles name the shown measurement "這筆", never "這次": an old reading must not read as just now.
// docs/27 (2026-12-13). Owner-approved plain, second-person wording; no judgement or reassurance.
public extension Status {
    var title: String {
        switch self {
        case .paused: String(localized: "讀取先暫停了")
        case .sourceUnavailable: String(localized: "目前拿不到資料")
        case .unavailable: String(localized: "剛剛沒更新成功")
        case .noVisibleSamples: String(localized: "還沒有量測可以看")
        case .invalidData: String(localized: "這筆資料先不解讀")
        case .contextExcluded: String(localized: "這筆先不拿來比較")
        case .policyUnavailable: String(localized: "先看看這筆數字")
        case .stale: String(localized: "這是一陣子前的量測")
        case .buildingBaseline: String(localized: "還在認識你的平常")
        case .ready: String(localized: "可以跟你平常比了")
        }
    }
}

public enum AssessmentText {
    /// AC-010 (2026-12-13). Measured but not comparable: the number leads and this quiet note follows.
    public static let notComparedNote = String(localized: "還不跟你的平常比較")

    /// AC-010. Which states lead with the HRV number instead of their title. Display only; no rule changes.
    public static func leadsWithValue(status: Status, value: Double?) -> Bool {
        guard value != nil else { return false }
        switch status {
        case .contextExcluded, .policyUnavailable, .buildingBaseline: return true
        default: return false
        }
    }

    public static func summary(status: Status, direction: Direction?) -> String {
        guard status == .ready else { return status.title }
        switch direction {
        case .below: return String(localized: "比你平常低")
        case .within: return String(localized: "跟你平常差不多")
        case .above: return String(localized: "比你平常高")
        case nil: return status.title
        }
    }
}
