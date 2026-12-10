import Foundation

/// BR-11 (M3). The Apple Health source line says when the app last read successfully, or that it has not yet.
public enum SourceText {
    public static func appleHealth(lastRead: Date?, now: Date, calendar: Calendar = .current,
                                   locale: Locale = .current) -> String {
        let head = String(localized: "資料來源：Apple 健康")
        guard let lastRead else { return head + " · " + String(localized: "尚未成功讀取") }
        return head + " · " + String(localized: "上次成功讀取") + " "
            + DisplayTime.text(lastRead, now: now, calendar: calendar, locale: locale)
    }
}
