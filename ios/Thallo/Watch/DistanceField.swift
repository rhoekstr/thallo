import SpriteKit
import ThalloEngine

/// The drawing measured on a grid: how far each spot is from the nearest line. The graphics chip turns that into a line of any weight,
/// so one small texture serves every copy and stays sharp at any size. Red is the distance to a line. Green is the distance to the edge
/// of the filled part, over half inside it.
struct DistanceField {
    static let cells = 256
    /// The farthest distance it holds, in the drawing's units.
    static let range = 0.25
    let texture: SKTexture
    /// The square it covers, in the drawing's units.
    let corner: Point, side: Double

    init(_ sketch: Sketch) {
        let n = Self.cells, hasClosed = sketch.outlines.contains(where: \.isClosed), all = sketch.fineLines
        let points = all.flatMap(\.points), low = points.reduce(points[0]) { pointwiseMin($0, $1) }, high = points.reduce(points[0]) { pointwiseMax($0, $1) }
        let side = max(high.x - low.x, high.y - low.y) + 2 * Self.range, corner = (low + high) / 2 - side / 2, step = side / Double(n)
        (self.corner, self.side) = (corner, side)

        // in cells from here on
        let range = Float(Self.range / step), far = range * range
        var line = [Float](repeating: far, count: n * n), edge = line, crossings = [[(x: Float, turn: Int)]](repeating: [], count: n)
        /// Notes the squared distance to one straight piece in the cells near it. Farther ones do not matter.
        func measure(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ into: inout [Float]) {
            let along = b - a, over = 1 / max((along * along).sum(), 1e-9), low = pointwiseMin(a, b) - range, high = pointwiseMax(a, b) + range
            let rows = max(0, Int(low.y)) ..< max(0, min(n, Int(high.y) + 1)), columns = max(0, Int(low.x)) ..< max(0, min(n, Int(high.x) + 1))
            into.withUnsafeMutableBufferPointer { cells in
                for row in rows {
                    for column in columns {
                        let q = SIMD2(Float(column) + 0.5, Float(row) + 0.5) - a, t = min(1, max(0, (q * along).sum() * over)), away = q - along * t, d = (away * away).sum()
                        if d < cells[row * n + column] { cells[row * n + column] = d }
                    }
                }
            }
        }
        for (outline, fine) in zip(sketch.outlines, all) {
            let p = simplify(fine.points[...], step / 6).map { SIMD2<Float>(($0 - corner) / step) }, isBody = outline.isClosed || !hasClosed
            for (a, b) in zip(p, p.dropFirst()) { measure(a, b, &line) }
            if p.count == 1 { measure(p[0], p[0], &line) }
            if outline.isClosed, let first = p.first, let last = p.last { measure(last, first, &line) }
            guard isBody else { continue }
            for (a, b) in zip(p, p.dropFirst() + [p[0]]) {
                measure(a, b, &edge)
                guard a.y != b.y else { continue }
                let (top, bottom) = (min(a.y, b.y), max(a.y, b.y))
                for row in max(0, Int((top - 0.5).rounded(.up))) ..< max(0, min(n, Int((bottom - 0.5).rounded(.up)))) {
                    crossings[row].append((a.x + (b.x - a.x) * (Float(row) + 0.5 - a.y) / (b.y - a.y), a.y < b.y ? 1 : -1))
                }
            }
        }
        var bytes = [UInt8](repeating: 255, count: n * n * 4)
        for row in 0 ..< n {
            let found = crossings[row].sorted { $0.x < $1.x }
            var next = 0, winding = 0
            for column in 0 ..< n {
                while next < found.count, found[next].x <= Float(column) + 0.5 { winding += found[next].turn; next += 1 }
                let i = row * n + column, away = edge[i].squareRoot() / range / 2
                bytes[i * 4] = UInt8(line[i].squareRoot() / range * 255)
                bytes[i * 4 + 1] = UInt8((winding != 0 ? 0.5 + away : 0.5 - away) * 255)
            }
        }
        texture = SKTexture(data: Data(bytes), size: CGSize(width: n, height: n))
        texture.filteringMode = .linear
    }
}
