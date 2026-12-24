import CoreGraphics
import simd

/// The drawing as triangles. Each corner is a point on the line plus a direction to push it by half the line's width,
/// so one mesh serves every copy at every line weight.
struct LineMesh {
    struct Corner { var x, y, pushX, pushY, isOutline: Float }
    private(set) var corners: [Corner] = [], indices: [UInt32] = []
    typealias P = SIMD2<Float>

    /// tolerance is how far the triangles may stray from the true curve, in the drawing's own units.
    init(outlines: [CGPath], fill: CGPath?, tolerance: Float) {
        if let fill { for loop in Self.flatten(fill, tolerance) { addFill(loop.points) } }
        for path in outlines { for line in Self.flatten(path, tolerance) { addLine(line.points, closed: line.closed, coarse: tolerance > 0.006, asOutline: fill != nil) } }
    }

    private mutating func corner(_ p: P, _ push: P = .zero, _ outline: Bool) -> UInt32 {
        corners.append(Corner(x: p.x, y: p.y, pushX: push.x, pushY: push.y, isOutline: outline ? 1 : 0))
        return UInt32(corners.count - 1)
    }

    private mutating func addLine(_ p: [P], closed: Bool, coarse: Bool, asOutline outline: Bool) {
        let n = p.count
        guard n > 1 else { return }
        let count = closed ? n : n - 1
        let along = (0 ..< count).map { simd_normalize(p[($0 + 1) % n] - p[$0]) }
        func side(_ d: P) -> P { P(-d.y, d.x) }
        for i in 0 ..< count {
            let a = p[i], b = p[(i + 1) % n], s = side(along[i])
            let q = [corner(a, s, outline), corner(a, -s, outline), corner(b, s, outline), corner(b, -s, outline)]
            indices += [q[0], q[1], q[2], q[2], q[1], q[3]]
        }
        /// Fills the wedge at p from one push direction to another.
        func wedge(_ p: P, _ from: P, by angle: Float) {
            let steps = max(1, Int((abs(angle) / (coarse ? 1.1 : 0.45)).rounded(.up))), middle = corner(p, .zero, outline)
            var last = corner(p, from, outline)
            for i in 1 ... steps {
                let t = angle * Float(i) / Float(steps), next = corner(p, P(from.x * cos(t) - from.y * sin(t), from.x * sin(t) + from.y * cos(t)), outline)
                indices += [middle, last, next]; last = next
            }
        }
        for i in (closed ? 0 : 1) ..< (closed ? n : n - 1) {
            let a = along[(i - 1 + count) % count], b = along[i], turn = atan2(a.x * b.y - a.y * b.x, simd_dot(a, b))
            if abs(turn) > 0.02 { wedge(p[i], turn > 0 ? -side(a) : side(a), by: turn) }
        }
        if !closed { wedge(p[0], side(along[0]), by: .pi); wedge(p[n - 1], -side(along[count - 1]), by: .pi) }
    }

    /// Cuts a simple loop into triangles by clipping its ears.
    private mutating func addFill(_ loop: [P]) {
        func cross(_ a: P, _ b: P, _ c: P) -> Float { (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x) }
        let area = loop.indices.reduce(Float(0)) { let a = loop[$1], b = loop[($1 + 1) % loop.count]; return $0 + a.x * b.y - a.y * b.x }
        let p = area < 0 ? loop.reversed() : loop, base = UInt32(corners.count)
        for q in p { _ = corner(q, .zero, false) }
        var left = Array(p.indices), i = 0, misses = 0
        while left.count > 3, misses < left.count {
            let n = left.count, a = left[(i + n - 1) % n], b = left[i % n], c = left[(i + 1) % n]
            let isEar = cross(p[a], p[b], p[c]) > 0 && !left.contains { $0 != a && $0 != b && $0 != c && cross(p[a], p[b], p[$0]) >= 0 && cross(p[b], p[c], p[$0]) >= 0 && cross(p[c], p[a], p[$0]) >= 0 }
            if isEar { indices += [a, b, c].map { base + UInt32($0) }; left.remove(at: i % n); misses = 0 } else { i += 1; misses += 1 }
            i %= left.count
        }
        if left.count == 3 { indices += left.map { base + UInt32($0) } }
    }

    static func flatten(_ path: CGPath, _ tolerance: Float) -> [(points: [P], closed: Bool)] {
        var lines: [(points: [P], closed: Bool)] = []
        func point(_ p: CGPoint) -> P { P(Float(p.x), Float(p.y)) }
        path.applyWithBlock { element in
            let e = element.pointee
            switch e.type {
            case .moveToPoint: lines.append(([point(e.points[0])], false))
            case .addLineToPoint: lines[lines.count - 1].points.append(point(e.points[0]))
            case .addCurveToPoint:
                let a = lines[lines.count - 1].points.last!, b = point(e.points[0]), c = point(e.points[1]), d = point(e.points[2])
                for i in 1 ... 16 {
                    let t = Float(i) / 16, u = 1 - t, start = a * (u * u * u) + b * (3 * u * u * t)
                    lines[lines.count - 1].points.append(start + c * (3 * u * t * t) + d * (t * t * t))
                }
            case .closeSubpath: lines[lines.count - 1].closed = true
            default: assertionFailure("The engine only writes lines and cubic curves")
            }
        }
        return lines.map { line in
            var p = line.points
            guard line.closed else { return (simplify(p, tolerance), false) }
            if simd_distance(p[0], p[p.count - 1]) < 1e-5 { p.removeLast() }
            let half = p.count / 2 // in two halves, so the start and the far side both stay put
            return (Array(simplify(Array(p[...half]), tolerance).dropLast() + simplify(Array(p[half...]) + [p[0]], tolerance).dropLast()), true)
        }
    }

    /// Ramer-Douglas-Peucker: drops points that sit within tolerance of a straight line.
    private static func simplify(_ p: [P], _ tolerance: Float) -> [P] {
        guard p.count > 2, let a = p.first, let b = p.last else { return p }
        let line = b - a, length = simd_length(line)
        var worst: Float = 0, at = 0
        for i in 1 ..< p.count - 1 {
            let d = p[i] - a, off = length < 1e-9 ? simd_length(d) : abs(line.x * d.y - line.y * d.x) / length
            if off > worst { (worst, at) = (off, i) }
        }
        guard worst > tolerance else { return [a, b] }
        return simplify(Array(p[...at]), tolerance).dropLast() + simplify(Array(p[at...]), tolerance)
    }
}
