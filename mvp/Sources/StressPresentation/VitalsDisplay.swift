import Foundation

/// BR-21. Respiration and blood oxygen: a value, a unit and a time. Never a judgement, a threshold or a colour grade.
public enum VitalsDisplay {
    public enum Kind: Sendable { case respiratoryRate, oxygenSaturation }

    public static func text(_ kind: Kind, value: Double?, at: Date?, now: Date, calendar: Calendar = .current,
                            locale: Locale = .current) -> (value: String, detail: String?) {
        guard let value, value.isFinite, value > 0 else {
            switch kind {
            case .respiratoryRate: return (String(localized: "目前沒有可顯示的呼吸率"), nil)
            case .oxygenSaturation: return (String(localized: "目前沒有可顯示的血氧"), nil)
            }
        }
        let number = value.formatted(.number.precision(.fractionLength(0...1)).locale(locale))
        let unit = kind == .respiratoryRate ? String(localized: "次／分") : "%"
        let detail = at.map { DisplayTime.text($0, now: now, calendar: calendar, locale: locale) }
        return ("\(number) \(unit)", detail)
    }
}
