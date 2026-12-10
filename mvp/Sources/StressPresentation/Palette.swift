import SwiftUI

/// Prototype palette. Original and restrained: paper, ink and one calm green-grey.
/// Colour never carries good or bad; HRV above or below the personal range is not a judgement.
public struct Palette: Sendable {
    public let background: Color
    public let ink: Color
    public let secondary: Color
    public let hairline: Color
    public let band: Color
    public let accent: Color

    public static let light = Palette(
        background: Color(red: 0.965, green: 0.957, blue: 0.937),
        ink: Color(red: 0.106, green: 0.106, blue: 0.102),
        secondary: Color(red: 0.42, green: 0.41, blue: 0.39),
        hairline: Color(red: 0.106, green: 0.106, blue: 0.102).opacity(0.22),
        band: Color(red: 0.24, green: 0.36, blue: 0.34).opacity(0.30),
        accent: Color(red: 0.24, green: 0.36, blue: 0.34))

    public static let dark = Palette(
        background: Color(red: 0.07, green: 0.075, blue: 0.072),
        ink: Color(red: 0.93, green: 0.92, blue: 0.89),
        secondary: Color(red: 0.62, green: 0.61, blue: 0.58),
        hairline: Color(red: 0.93, green: 0.92, blue: 0.89).opacity(0.24),
        band: Color(red: 0.50, green: 0.66, blue: 0.62).opacity(0.34),
        accent: Color(red: 0.50, green: 0.66, blue: 0.62))
}
