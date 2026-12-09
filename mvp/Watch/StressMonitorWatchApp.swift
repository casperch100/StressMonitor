import Foundation
import SwiftUI
import StressWatchUI

@main
struct StressMonitorWatchApp: App {
    // TC-026-D. UI tests pass this to isolate the local synthetic path from a restored companion context.
    private let options: WatchTodayView.Options = {
        let localOnly = ProcessInfo.processInfo.arguments.contains("-watchDemoLocalOnly")
        return WatchTodayView.Options(usesCompanion: !localOnly, resetsLocalDemo: localOnly)
    }()

    var body: some Scene {
        WindowGroup {
            WatchTodayView(options: options)
        }
    }
}
