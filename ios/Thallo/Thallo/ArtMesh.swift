import CoreGraphics
import ThalloEngine

/// A drawing as triangles. Every corner sits on a piece of line and is pushed off it by the line's weight, measured along and
/// across that piece. The graphics chip does the pushing after a copy is in place, so one mesh serves every copy, even bent ones.
struct ArtMesh {
    /// Matches Corner in the Metal code.
    struct Corner {
        var from, to, push: SIMD2<Float>
        /// 1 when the corner belongs to the far end of its piece.
        var end: Float = 0
        /// 1 for the outline of a filled shape, which is drawn in the ground color.
        var isOutline: Float = 0
    }
    private(set) var corners: [Corner] = []
    private(set) var indices: [UInt32] = []

    /// For copies that keep their shape. tolerance is how far the triangles may stray, in the drawing's units.
    init(copiesOf sketch: Sketch, isFilled: Bool, tolerance: Double) {
        let arc = tolerance > 0.006 ? 1.1 : 0.35
        if isFilled { addFill(sketch.body.map { flatten($0, tolerance) }) }
        for outline in sketch.outlines { addLine(flatten(outline, tolerance), isClosed: outline.isClosed, arc: arc, isOutline: isFilled) }
    }

    /// For copies that bend, from every skip-th point of the drawing, or its finer lines when skip is 0.
    init(bending sketch: Sketch, isFilled: Bool, skip: Int) {
        let few = max(1, skip)
        let lines = (skip == 0 ? sketch.fineLines : sketch.lines).map { line in
            let last = line.points.count - 1
            return (points: stride(from: 0, through: last, by: few).map { line.points[$0] } + (last % few != 0 ? [line.points[last]] : []), isClosed: line.isClosed)
        }
        if isFilled { addFill(lines.filter(\.isClosed).map(\.points)) }
        // bending changes the angle between two pieces a little, so the joints get some spare width
        for line in lines { addLine(line.points, isClosed: false, arc: skip > 2 ? 1.1 : 0.45, isOutline: isFilled, spare: 0.3) }
    }

    /// One piece of line with round ends, for loose segments.
    init(capsuleSteps steps: Int) {
        for i in 0 ... 1 {
            for j in 0 ... steps {
                let a = Double.pi * (Double(j) / Double(steps) + 0.5) + (i == 1 ? .pi : 0)
                corners.append(Corner(from: .zero, to: .zero, push: SIMD2(Float(cos(a)), Float(sin(a))), end: Float(i)))
            }
        }
        indices = (1 ..< corners.count - 1).flatMap { [0, UInt32($0), UInt32($0 + 1)] }
    }

    private mutating func corner(_ from: Point, _ to: Point, _ push: Point = .zero, end: Bool = false, _ isOutline: Bool) -> UInt32 {
        corners.append(Corner(from: SIMD2(from), to: SIMD2(to), push: SIMD2(push), end: end ? 1 : 0, isOutline: isOutline ? 1 : 0))
        return UInt32(corners.count - 1)
    }

    /// Pieces may overlap freely, because a copy paints each pixel only once.
    private mutating func addLine(_ all: [Point], isClosed: Bool, arc: Double, isOutline: Bool, spare: Double = 0) {
        var p: [Point] = []
        for q in all where p.isEmpty || length(q - p[p.count - 1]) > 1e-9 { p.append(q) }
        if isClosed, p.count > 1, length(p[0] - p[p.count - 1]) <= 1e-9 { p.removeLast() }
        let n = p.count, count = isClosed ? n : n - 1
        guard n > 1 else { return }
        for i in 0 ..< count {
            let a = p[i], b = p[(i + 1) % n]
            // the middle corners meet the joints exactly, so no hairline cracks open up
            let q = [false, true].flatMap { end in [1.0, 0, -1].map { corner(a, b, Point(0, $0), end: end, isOutline) } }
            for (j, k) in [(0, 1), (1, 2)] { indices += [q[j], q[k], q[j + 3], q[j + 3], q[k], q[k + 3]] }
        }
        /// Fills between two angles around one end of piece i, measured from the way the piece runs.
        func wedge(_ i: Int, end: Bool, from start: Double, to stop: Double) {
            let a = p[i], b = p[(i + 1) % n], steps = max(1, Int((abs(stop - start) / arc).rounded(.up))), middle = corner(a, b, .zero, end: end, isOutline)
            var last = corner(a, b, Point(cos(start), sin(start)), end: end, isOutline)
            for j in 1 ... steps {
                let t = start + (stop - start) * Double(j) / Double(steps), next = corner(a, b, Point(cos(t), sin(t)), end: end, isOutline)
                indices += [middle, last, next]
                last = next
            }
        }
        for i in (isClosed ? 0 : 1) ..< count {
            let before = p[i] - p[(i - 1 + n) % n], after = p[(i + 1) % n] - p[i]
            let turn = atan2(before.x * after.y - before.y * after.x, before.x * after.x + before.y * after.y)
            guard abs(turn) > 1e-5 || spare > 0 else { continue }
            let side = turn > 0 ? -Double.pi / 2 : .pi / 2, lap = max(spare, 0.03), back = turn > 0 ? -lap : lap
            wedge(i, end: false, from: side - turn + back, to: side - back)
            if spare > 0 { wedge(i, end: false, from: -side - spare, to: -side + spare) }
        }
        guard !isClosed else { return }
        wedge(0, end: false, from: .pi / 2, to: .pi * 3 / 2)
        wedge(count - 1, end: true, from: -.pi / 2, to: .pi / 2)
    }

    private mutating func addFill(_ loops: [[Point]]) {
        for p in fillTriangles(loops) { indices.append(corner(p, p, .zero, false)) }
    }
}

private func length(_ p: Point) -> Double { hypot(p.x, p.y) }

private func flatten(_ outline: Outline, _ tolerance: Double) -> [Point] {
    var p: [Point] = []
    for command in outline.path {
        switch command {
        case .move(let q), .line(let q): p.append(q)
        case .curve(let b, let c, let d):
            let a = p[p.count - 1]
            let bend = 6 * max(length(a - b * 2 + c), length(b - c * 2 + d)), steps = min(64, max(1, Int((bend / (4 * tolerance)).squareRoot().rounded(.up))))
            for i in 1 ... steps {
                let t = Double(i) / Double(steps), u = 1 - t, start = a * (u * u * u) + b * (3 * u * u * t)
                p.append(start + c * (3 * u * t * t) + d * (t * t * t))
            }
        case .close: break
        }
    }
    guard outline.isClosed, p.count > 3 else { return simplify(p[...], tolerance / 2) }
    let half = p.count / 2 // in two halves, so the start and the far side both stay put
    return simplify(p[...half], tolerance / 2).dropLast() + simplify(p[half...], tolerance / 2)
}

/// Cuts loops into triangles, filling everything they wind around, even where they cross themselves.
///
/// It slices the shape into level bands at every point and crossing. Neighboring bands share all their corners,
/// so nothing opens up between them when the shape is bent.
func fillTriangles(_ loops: [[Point]]) -> [Point] {
    struct Edge {
        let top, bottom: Point, winding: Int
        func x(_ y: Double) -> Double { top.x + (bottom.x - top.x) * min(1, max(0, (y - top.y) / (bottom.y - top.y))) }
    }
    let tiny = 1e-7
    var edges: [Edge] = [], levels: [Double] = []
    for loop in loops where loop.count > 2 {
        for (i, a) in loop.enumerated() {
            let b = loop[(i + 1) % loop.count]
            levels.append(a.y)
            if abs(a.y - b.y) > tiny { edges.append(a.y < b.y ? Edge(top: a, bottom: b, winding: 1) : Edge(top: b, bottom: a, winding: -1)) }
        }
    }
    edges.sort { $0.top.y < $1.top.y }
    for (i, e) in edges.enumerated() {
        for f in edges[(i + 1)...] {
            guard f.top.y < e.bottom.y - tiny else { break }
            let y0 = f.top.y, y1 = min(e.bottom.y, f.bottom.y), d0 = e.x(y0) - f.x(y0), d1 = e.x(y1) - f.x(y1)
            if d0 * d1 < 0 { levels.append(y0 + (y1 - y0) * d0 / (d0 - d1)) }
        }
    }
    levels.sort()
    var y: [Double] = []
    for level in levels where y.isEmpty || level - y[y.count - 1] > tiny { y.append(level) }
    guard y.count > 1 else { return [] }

    struct Span { let topLeft, topRight, bottomLeft, bottomRight: Double }
    var bands: [[Span]] = [], shared = [[Double]](repeating: [], count: y.count), first = 0
    for i in 0 ..< y.count - 1 {
        let y0 = y[i], y1 = y[i + 1], middle = (y0 + y1) / 2
        while first < edges.count, edges[first].bottom.y <= middle, edges[first].top.y <= middle { first += 1 }
        var active: [(x: Double, edge: Edge)] = []
        for e in edges[first...] { if e.top.y >= middle { break }; if e.bottom.y > middle { active.append((e.x(middle), e)) } }
        active.sort { $0.x < $1.x }
        var winding = 0, left: Edge?, spans: [Span] = []
        for (_, e) in active {
            if winding == 0 { left = e }
            winding += e.winding
            if winding == 0, let l = left { spans.append(Span(topLeft: l.x(y0), topRight: e.x(y0), bottomLeft: l.x(y1), bottomRight: e.x(y1))) }
        }
        for s in spans { shared[i] += [s.topLeft, s.topRight]; shared[i + 1] += [s.bottomLeft, s.bottomRight] }
        bands.append(spans)
    }
    for i in shared.indices { shared[i].sort() }
    func corners(_ i: Int, _ a: Double, _ b: Double) -> [Point] {
        var out = [Point(a, y[i])]
        for x in shared[i] where x > out[out.count - 1].x + tiny && x < b - tiny { out.append(Point(x, y[i])) }
        if b > a + tiny { out.append(Point(b, y[i])) }
        return out
    }
    var out: [Point] = []
    for (i, spans) in bands.enumerated() {
        for s in spans {
            let top = corners(i, s.topLeft, s.topRight), bottom = corners(i + 1, s.bottomLeft, s.bottomRight)
            var t = 0, b = 0
            while t < top.count - 1 || b < bottom.count - 1 { // walk both sides at the same pace
                let goesTop = b == bottom.count - 1 || (t < top.count - 1 && Double(t + 1) * Double(bottom.count - 1) <= Double(b + 1) * Double(top.count - 1))
                out += goesTop ? [top[t], top[t + 1], bottom[b]] : [top[t], bottom[b], bottom[b + 1]]
                if goesTop { t += 1 } else { b += 1 }
            }
        }
    }
    return out
}
