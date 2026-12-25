import CoreGraphics
import ThalloEngine
import UIKit

/// The view of every style at once. Each tile is a small picture of the whole screen, so picking one simply flies the camera into it.
struct AllStyles {
    /// Runs from 0, all the tiles, to 1, one tile filling the screen, over half a second.
    var zoom = 1.0
    var goal = 0.0
    /// The tile the camera is on.
    var center: Int
    /// The last tile drawn. -1 when all of them need drawing.
    var last = -1
    /// How many still show an older look.
    var stale = 9

    /// Where nine tiles sit. clear is the room the buttons and the title take, or nothing for a sheet to be saved.
    static func boxes(_ size: CGSize, clear: UIEdgeInsets = .zero) -> [CGRect] {
        let gap = 8.0, pad = 10.0, left = max(pad, clear.left), right = max(pad, clear.right), top = max(pad, clear.top), foot = max(pad, clear.bottom)
        let s = min((size.width - left - right - 2 * gap) / 3 / size.width, (size.height - foot - top - 2 * gap) / 3 / size.height), w = size.width * s, h = size.height * s
        let x = left + (size.width - left - right - 3 * w - 2 * gap) / 2, y = top + (size.height - foot - top - 3 * h - 2 * gap) / 2
        return (0 ..< 9).map { CGRect(x: x + Double($0 % 3) * (w + gap), y: y + Double($0 / 3) * (h + gap), width: w, height: h) }
    }

    /// The zoom, easing in and out.
    var eased: Double { zoom * zoom * (3 - 2 * zoom) }

    /// The tiles as the camera sees them, and the radius of their corners.
    func seen(_ boxes: [CGRect], width: Double) -> (boxes: [CGRect], corner: Double) {
        let from = boxes[center], full = width / from.width, k = pow(full, eased), x = from.minX * (full - k) / (full - 1), y = from.minY * (full - k) / (full - 1)
        return (boxes.map { CGRect(x: ($0.minX - from.minX) * k + x, y: ($0.minY - from.minY) * k + y, width: $0.width * k, height: $0.height * k) }, 14 * k * (1 - eased))
    }
}
