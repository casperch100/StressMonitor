import AppKit
import SwiftUI
import StressPrototype
import StressPresentation
import StressDomain

// Renders the prototype states to PNG sheets. Usage: PrototypeRender <output-directory>
@MainActor
func render<V: View>(_ view: V, to url: URL) throws {
    let renderer = ImageRenderer(content: view)
    renderer.scale = 2
    guard let image = renderer.nsImage, let tiff = image.tiffRepresentation,
          let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else {
        throw CocoaError(.fileWriteUnknown)
    }
    try png.write(to: url)
}

let out = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? ".", isDirectory: true)
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

let phone: [SampleScreen] = [.within, .above, .stale, .building, .paused]
let watch: [SampleScreen] = [.within, .above, .stale, .building]

try MainActor.assumeIsolated {
    for (name, palette) in [("light", Palette.light), ("dark", Palette.dark)] {
        let sheet = HStack(spacing: 24) { ForEach(phone, id: \.name) { TodayPrototype(sample: $0, palette: palette) } }
            .padding(24).background(Color.gray.opacity(0.35))
        try render(sheet, to: out.appendingPathComponent("today-\(name).png"))
        for s in phone {
            try render(TodayPrototype(sample: s, palette: palette), to: out.appendingPathComponent("today-\(s.name)-\(name).png"))
        }
        let trend = HStack(spacing: 24) {
            TrendPrototype(style: .points, palette: palette)
            TrendPrototype(style: .ranges, palette: palette)
        }
        .padding(24).background(Color.gray.opacity(0.35))
        try render(trend, to: out.appendingPathComponent("trend-\(name).png"))
        // watchOS is dark-first; the light sheet only checks contrast.
        let watchSheet = HStack(spacing: 20) { ForEach(watch, id: \.name) { WatchPrototype(sample: $0, palette: palette) } }
            .padding(20).background(Color.black)
        try render(watchSheet, to: out.appendingPathComponent("watch-\(name).png"))
    }
}
print("rendered to \(out.path)")
