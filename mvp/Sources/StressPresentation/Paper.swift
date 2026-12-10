import SwiftUI

/// The calm paper (light) and ink (dark) background used by Today and Trends.
public struct Paper: View {
    @Environment(\.colorScheme) private var scheme
    public init() {}
    public var body: some View {
        (scheme == .dark ? Palette.dark : Palette.light).background.ignoresSafeArea()
    }
}
