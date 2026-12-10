import Foundation

/// BR-20. A count and a time, nothing else: no goal, progress or judgement, and never 0 for "no data".
public enum StepsDisplay {
    /// The count with a thousands separator and no unit, for tight places such as the Watch.
    public static func digits(_ count: Int, locale: Locale = .current) -> String {
        count.formatted(.number.locale(locale))
    }

    public static func text(count: Int?, asOf: Date?, now: Date, calendar: Calendar = .current,
                            locale: Locale = .current) -> (value: String, detail: String?) {
        guard let count, count >= 0 else { return (String(localized: "目前沒有可顯示的步數"), nil) }
        let number = digits(count, locale: locale)
        let value = "\(number) " + String(localized: "步")
        guard let asOf else { return (value, nil) }
        return (value, String(localized: "截至") + " " + DisplayTime.text(asOf, now: now, calendar: calendar, locale: locale))
    }
}
