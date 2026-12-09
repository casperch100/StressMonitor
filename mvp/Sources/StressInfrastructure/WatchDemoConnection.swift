#if os(iOS) || os(watchOS)
import Combine
import Foundation
import WatchConnectivity
import StressApplication

#if os(iOS)
/// P3-9. The last hand-off to WatchConnectivity. `queued` means accepted for delivery, not delivered.
public enum WatchDemoSyncState: Equatable, Sendable {
    case idle, unavailable, queued(Date), failed
}
#endif

@MainActor
public final class WatchDemoConnection: NSObject, ObservableObject, WCSessionDelegate {
    @Published public private(set) var received: WatchDemoSummary?

    public func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    #if os(iOS)
    private enum Outgoing { case summary(Data), retracted }

    @Published public private(set) var syncState = WatchDemoSyncState.idle
    private var outgoing: Outgoing?

    public func publish(_ summary: WatchDemoSummary) {
        guard let data = try? JSONEncoder().encode(summary) else {
            syncState = .failed
            return
        }
        outgoing = .summary(data)
        sendLatest()
    }

    /// P3-7. Tells the Watch that the iPhone no longer offers a synthetic summary.
    public func retract() {
        outgoing = .retracted
        sendLatest()
    }

    private func sendLatest() {
        guard WCSession.isSupported(), let outgoing else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        guard session.isPaired, session.isWatchAppInstalled else {
            syncState = .unavailable
            return
        }
        let context: [String: Any] = switch outgoing {
        case .summary(let data): [WatchDemoSummary.contextKey: data]
        case .retracted: [WatchDemoSummary.retractedKey: true]
        }
        do {
            try session.updateApplicationContext(context)
            syncState = .queued(Date())
        } catch {
            syncState = .failed
        }
    }

    nonisolated public func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in self.sendLatest() }
    }

    nonisolated public func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated public func sessionDidDeactivate(_ session: WCSession) {
        Task { @MainActor in self.activate() }
    }
    #endif

    nonisolated public func session(_ session: WCSession,
                                    activationDidCompleteWith state: WCSessionActivationState,
                                    error: (any Error)?) {
        guard state == .activated else { return }
        #if os(iOS)
        Task { @MainActor in self.sendLatest() }
        #else
        accept(session.receivedApplicationContext)
        #endif
    }

    #if os(watchOS)
    nonisolated public func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
        accept(context)
    }

    nonisolated private func accept(_ context: [String: Any]) {
        if let data = context[WatchDemoSummary.contextKey] as? Data {
            guard let summary = WatchDemoSummary.decode(data) else { return }
            Task { @MainActor in
                if let received, received.calculatedAt > summary.calculatedAt { return }
                received = summary
            }
        } else if context[WatchDemoSummary.retractedKey] as? Bool == true {
            // P3-7. The latest context withdraws the iPhone summary.
            Task { @MainActor in received = nil }
        }
    }
    #endif
}
#endif
