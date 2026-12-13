import Foundation

// RQ-040, BR-22, docs/31. Teaches how to read each number; never says whether a number is good or bad.
// Every physiological sentence is backed by one of the listed, checked sources (URLs live in docs/31: the app never links out). Text approved by the owner on 2026-12-12.
public enum ReadingGuide {
    public enum Topic: String, CaseIterable, Sendable, Identifiable {
        case gauge, hrv, heartRate, restingHeartRate, respiratoryRate, oxygenSaturation, steps, sleep
        public var id: String { rawValue }
    }

    public struct Source: Sendable, Equatable, Identifiable {
        public let id: String
        public let title: String
    }

    public struct Entry: Sendable {
        public let topic: Topic
        public let title: String
        public let whatItIs: String
        public let howToRead: String
        public let influences: String?
        public let sources: [Source]
    }

    public static let sources: [Source] = [review, vitals, bloodOxygen]

    private static let review = Source(
        id: "S1", title: "Shaffer & Ginsberg (2017), An Overview of Heart Rate Variability Metrics and Norms")
    private static let vitals = Source(
        id: "S2", title: "Apple 支援：Track your overnight and daytime vitals with Apple Watch")
    private static let bloodOxygen = Source(
        id: "S3", title: "Apple 支援：How to use the Blood Oxygen app on Apple Watch")

    public static let reminder = String(localized: "這些數字幫你了解自己的變化，不是醫療檢測。身體不舒服時，請直接找醫師。")

    public static func entry(_ topic: Topic) -> Entry {
        switch topic {
        case .gauge:
            Entry(topic: topic, title: String(localized: "怎麼看這條線"),
                  whatItIs: String(localized: "淡色的帶子是你自己平常的範圍，圓點是這一筆。"),
                  howToRead: String(localized: "圓點在帶子裡，代表這筆跟你平常差不多；在外面，代表比你平常高或低。這是跟你自己比，不代表好或壞。偶爾一筆在外面很常見，看幾天的走向比看一筆更有意思。還不能比較時，只會顯示數字和時間，原因寫在最上面。"),
                  influences: nil, sources: [])
        case .hrv:
            Entry(topic: topic, title: String(localized: "HRV（心率變異性）"),
                  whatItIs: String(localized: "心跳和心跳之間的時間，其實每次都有一點不一樣，HRV 就是在看這個變化。"),
                  howToRead: String(localized: "每個人的 HRV 差很多，會受年齡、性別和量測方式影響，所以這個 App 只拿你跟你自己比。數字比較高不一定比較好。"),
                  influences: String(localized: "藥物、海拔、喝酒，甚至生病，都可能讓這類數字改變。"),
                  sources: [review, vitals])
        case .heartRate:
            Entry(topic: topic, title: String(localized: "心率"),
                  whatItIs: String(localized: "手錶量到的每分鐘心跳次數。"),
                  howToRead: String(localized: "一筆心率只代表量到的那一刻，請搭配旁邊的量測時間看。"),
                  influences: nil, sources: [])
        case .restingHeartRate:
            Entry(topic: topic, title: String(localized: "靜息心率"),
                  whatItIs: String(localized: "你在休息時的心率。"),
                  howToRead: String(localized: "跟你自己最近的數字比，比單看一天更有意義。"),
                  influences: String(localized: "藥物、海拔、喝酒或生病都可能讓它改變。"),
                  sources: [vitals])
        case .respiratoryRate:
            Entry(topic: topic, title: String(localized: "呼吸率"),
                  whatItIs: String(localized: "每分鐘呼吸的次數；Apple Watch 主要在你戴著睡覺時估計。"),
                  howToRead: String(localized: "這裡只顯示最近一筆的數字和時間，常常會是昨晚的。"),
                  influences: String(localized: "藥物、海拔、喝酒或生病都可能讓它改變；手錶戴得太鬆，也可能量不準。"),
                  sources: [vitals])
        case .oxygenSaturation:
            Entry(topic: topic, title: String(localized: "血氧飽和度"),
                  whatItIs: String(localized: "手錶估計的血液含氧比例。Apple 說明它只用於一般健身與健康參考，不是醫療用途。"),
                  howToRead: String(localized: "這裡只顯示最近一筆的數字和時間。手錶通常在你沒在動、或睡覺時偶爾量一次。"),
                  influences: String(localized: "錶帶太鬆、在冷的地方、某些刺青、手在動或手臂垂著握拳，都可能讓量測失敗或不準。"),
                  sources: [bloodOxygen])
        case .sleep:
            // ADR-013. Describes how the number is made; no physiological claim, so no source is needed.
            Entry(topic: topic, title: String(localized: "昨晚睡眠"),
                  whatItIs: String(localized: "Apple Watch 記錄的睡著時間加總，從前一天傍晚到今天中午之間計算，清醒和只是躺在床上的時間不算。"),
                  howToRead: String(localized: "下面是第一次睡著到最後一次醒來的時間。這裡只看 Apple Watch 的紀錄，所以可能和健康 App 的數字有一點不同。沒有戴錶睡覺，或沒有允許讀取睡眠時，會顯示暫無資料；可以到設定頁請求權限，或在 Apple 健康查看。"),
                  influences: nil, sources: [])
        case .steps:
            Entry(topic: topic, title: String(localized: "今日步數"),
                  whatItIs: String(localized: "從今天凌晨到現在，Apple 健康記錄到的步數合計。"),
                  howToRead: String(localized: "只是記錄，沒有目標；沒帶手機或沒戴手錶的時候就不會算到。"),
                  influences: nil, sources: [])
        }
    }
}
