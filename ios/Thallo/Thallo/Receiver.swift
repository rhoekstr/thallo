import Foundation
import WatchConnectivity

/// Takes in drawings from the watch. iOS wakes the app for them, so they can arrive while it is closed.
final class Receiver: NSObject, WCSessionDelegate {
    /// Answers whether the drawing was good.
    private let open: (Parcel) async -> Bool

    /// nil on an iPad, which has no watch.
    init?(open: @escaping (Parcel) async -> Bool) {
        guard WCSession.isSupported() else { return nil }
        self.open = open
        super.init()
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    private func take(_ data: Data) async -> Bool {
        guard let parcel = try? JSONDecoder().decode(Parcel.self, from: data) else { return false }
        return await open(parcel)
    }

    // the system calls these away from the main thread
    nonisolated func session(_ session: WCSession, didReceiveMessageData data: Data, replyHandler: @escaping (Data) -> Void) {
        nonisolated(unsafe) let reply = replyHandler
        Task { @MainActor in reply(Data([await take(data) ? 1 : 0])) }
    }
    nonisolated func session(_ session: WCSession, didReceiveUserInfo info: [String: Any]) {
        guard let data = info[Parcel.key] as? Data else { return }
        Task { @MainActor in _ = await take(data) }
    }
    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: (any Error)?) {}
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    /// Another watch took over.
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }
}
