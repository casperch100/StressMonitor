import Foundation
import StressDomain

// P3-8. Shared by the iPhone and Watch so the two summaries use the same wording.
// BR-11 (M11). Titles name the shown measurement "這筆", never "這次": an old reading must not read as just now.
public extension Status {
    var title: String {
        switch self {
        case .paused: String(localized: "已暫停讀取")
        case .sourceUnavailable: String(localized: "目前無法取得資料")
        case .unavailable: String(localized: "暫時無法更新")
        case .noVisibleSamples: String(localized: "目前沒有可顯示的量測")
        case .invalidData: String(localized: "這筆量測暫時無法解讀")
        case .contextExcluded: String(localized: "這筆量測暫不比較")
        case .policyUnavailable: String(localized: "這筆先看量測數字")
        case .stale: String(localized: "上一筆量測已有一段時間")
        case .buildingBaseline: String(localized: "平常的參考範圍準備中")
        case .ready: String(localized: "可與平常比較")
        }
    }
}

public enum AssessmentText {
    public static func summary(status: Status, direction: Direction?) -> String {
        guard status == .ready else { return status.title }
        switch direction {
        case .below: return String(localized: "比平常低")
        case .within: return String(localized: "和平常差不多")
        case .above: return String(localized: "比平常高")
        case nil: return status.title
        }
    }
}
