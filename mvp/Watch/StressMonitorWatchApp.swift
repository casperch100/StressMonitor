import Foundation
import SwiftUI
import StressWatchUI

@main
struct StressMonitorWatchApp: App {
    // TC-026-D. UI tests pass this to isolate the local synthetic path from a restored companion context.
    // ADR-012. Test-only launch arguments are honoured in Debug builds of the package only.
    private let options = WatchTodayView.Options.fromLaunchArguments()

    var body: some Scene {
        WindowGroup {
            WatchTodayView(options: options)
        }
    }
}
