import CoreGraphics
import Foundation
import ThalloEngine

/// Where the camera is: pinch to come closer. It never shows past the edge of the screen, so at 1 the piece sits exactly in the middle.
struct Camera: Equatable {
    /// How close it is.
    var zoom = 1.0
    /// How far the middle of the piece has moved from the middle of the screen, in points.
    var x = 0.0, y = 0.0

    static let home = Camera()
    var isHome: Bool { zoom == 1 }

    /// From here, zoom while the piece under one spot goes with it to another. Spots are measured from the middle of the screen.
    func aimed(zoom goal: Double, at spot: Point = .zero, to end: Point? = nil, screen: CGSize, closest: Double) -> Camera {
        let z = min(closest, max(1, goal)), k = z / zoom, end = end ?? spot
        guard z > 1 else { return .home }
        func hold(_ v: Double, _ side: Double) -> Double { let room = side / 2 * (z - 1); return min(room, max(-room, v)) }
        return Camera(zoom: z, x: hold(end.x - (spot.x - x) * k, screen.width), y: hold(end.y - (spot.y - y) * k, screen.height))
    }

    /// Part of the way in, along a straight path: 0 is the whole piece, 1 is this view.
    func part(_ part: Double) -> Camera {
        guard !isHome else { return .home }
        let z = pow(zoom, part), k = (z - 1) / (zoom - 1)
        return Camera(zoom: z, x: x * k, y: y * k)
    }
}
