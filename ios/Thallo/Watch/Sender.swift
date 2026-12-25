import WatchConnectivity

/// Hands drawings to the iPhone, from one of a person's devices to the other.
final class Sender: NSObject, WCSessionDelegate {
    enum Outcome { case arrived, waiting, noApp, failed }
    private let session = WCSession.default
    private var answers: [UUID: CheckedContinuation<Bool?, Never>] = [:]

    override init() {
        super.init()
        session.delegate = self
        session.activate()
    }

    func send(_ parcel: Parcel) async -> Outcome {
        guard let data = parcel.packed() else { return .failed }
        for _ in 0 ..< 20 where session.activationState != .activated { try? await Task.sleep(for: .milliseconds(100)) } // it takes a moment after opening
        guard session.activationState == .activated else { return .failed }
        guard session.isCompanionAppInstalled else { return .noApp }
        if session.isReachable, let isGood = await ask(parcel.id, data) { return isGood ? .arrived : .failed }
        // the watch keeps it, and hands it over when the iPhone is near
        session.transferUserInfo([Parcel.key: data])
        return .waiting
    }

    /// Whether the iPhone took it, or nil when there is no answer.
    private func ask(_ id: UUID, _ data: Data) async -> Bool? {
        await withCheckedContinuation { answer in
            answers[id] = answer
            session.sendMessageData(data, replyHandler: { @Sendable reply in Task { @MainActor in self.finish(id, reply.first == 1) } },
                                    errorHandler: { @Sendable _ in Task { @MainActor in self.finish(id, nil) } })
            Task { try? await Task.sleep(for: .seconds(6)); finish(id, nil) }
        }
    }
    /// Only the first answer counts.
    private func finish(_ id: UUID, _ isGood: Bool?) { answers.removeValue(forKey: id)?.resume(returning: isGood) }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: (any Error)?) {}
}
