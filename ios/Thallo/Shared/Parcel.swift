import Foundation
import ThalloEngine

/// A drawing and its look, on their way from the watch to the iPhone.
struct Parcel: Codable {
    /// So one that arrives twice opens once.
    var id = UUID()
    let strokes: [[Point]], look: Look

    /// Its name in a message.
    nonisolated static let key = "drawing"
    /// What Apple lets the watch send at once is 65,536 bytes.
    private static let most = 60_000

    /// Ready to send, without points that make no difference to see. nil when it is still too large.
    func packed() -> Data? {
        let light = Parcel(id: id, strokes: strokes.map { line in simplify(line[...], 0.002).map { ($0 * 10_000).rounded(.toNearestOrAwayFromZero) / 10_000 } }, look: look)
        guard let data = try? JSONEncoder().encode(light), data.count <= Self.most else { return nil }
        return data
    }

    /// Whether it can be shown as it is.
    func isSound(_ design: Design) -> Bool {
        var history = History()
        history.note(strokes, look, limits: design.history)
        return !strokes.isEmpty && history.isSound(design)
    }
}
