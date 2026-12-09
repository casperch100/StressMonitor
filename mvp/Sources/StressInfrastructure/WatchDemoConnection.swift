#if os(iOS) || os(watchOS)
import Combine
import Foundation
import WatchConnectivity
import StressApplication

@MainActor
public final class WatchDemoConnection: NSObject, ObservableObject, WCSessionDelegate {
    @Published public private(set) var received: WatchDemoSummary?
    private var outgoing: Data?

    public func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    #if os(iOS)
    public func publish(_ summary: WatchDemoSummary) {
        guard let data = try? JSONEncoder().encode(summary) else { return }
        outgoing = data
        sendLatest()
    }

    private func sendLatest() {
        guard WCSession.isSupported(), let outgoing else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else { return }
        try? session.updateApplicationContext([WatchDemoSummary.contextKey: outgoing])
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
        accept(session.receivedApplicationContext[WatchDemoSummary.contextKey] as? Data)
        #endif
    }

    #if os(watchOS)
    nonisolated public func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
        accept(context[WatchDemoSummary.contextKey] as? Data)
    }

    nonisolated private func accept(_ data: Data?) {
        guard let data, let summary = WatchDemoSummary.decode(data) else { return }
        Task { @MainActor in
            if let received, received.calculatedAt > summary.calculatedAt { return }
            received = summary
        }
    }
    #endif
}
#endif
