import SwiftUI
import StressDomain

// P3-8. Shared by the iPhone and Watch so the two summaries use the same wording.
public extension Status {
    var title: LocalizedStringKey {
        switch self {
        case .paused: "已暫停讀取"
        case .sourceUnavailable: "目前無法取得資料"
        case .unavailable: "暫時無法更新"
        case .noVisibleSamples: "目前沒有可顯示的量測"
        case .invalidData: "這筆量測暫時無法解讀"
        case .contextExcluded: "這次量測暫不比較"
        case .policyUnavailable: "這次先看量測數字"
        case .stale: "上一筆量測已有一段時間"
        case .buildingBaseline: "平常的參考範圍準備中"
        case .ready: "可與平常比較"
        }
    }
}

public enum AssessmentText {
    public static func summary(status: Status, direction: Direction?) -> LocalizedStringKey {
        guard status == .ready else { return status.title }
        switch direction {
        case .below: return "比平常低"
        case .within: return "和平常差不多"
        case .above: return "比平常高"
        case nil: return status.title
        }
    }
}
