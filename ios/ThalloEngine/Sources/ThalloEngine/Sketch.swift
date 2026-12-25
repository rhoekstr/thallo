import Foundation

/// One stroke, cleaned: evenly spaced, smoothed, and simplified.
public struct Outline: Sendable {
    public enum Command: Sendable { case move(Point), line(Point), curve(Point, Point, to: Point), close }
    let points: [Point]
    public let isClosed: Bool

    init(_ raw: [Point]) {
        guard raw.count > 1, raw.contains(where: { $0.distance(to: raw[0]) >= 0.01 }) else { // a tap becomes a small ring
            points = (0 ..< 10).map { raw[0] + .polar(Double($0) / 10 * fullTurn, 0.05) }
            isClosed = true
            return
        }
        isClosed = isClosedLoop(raw)
        var p = resample(raw, every: 0.03)
        if isClosed { p.removeLast() }
        let n = p.count
        for _ in 0 ..< 6 {
            let old = p
            for i in 0 ..< n where isClosed || (i > 0 && i < n - 1) { p[i] = (old[(i - 1 + n) % n] + 2 * old[i] + old[(i + 1) % n]) / 4 }
        }
        if isClosed { // in two halves, so the simplified loop keeps its far side
            p.append(p[0])
            let half = p.count / 2
            p = Array((simplify(p[...half], 0.012).dropLast() + simplify(p[half...], 0.012)).dropLast())
        } else { p = simplify(p[...], 0.012) }
        points = p
    }

    /// The four points of each piece of curve, start first.
    private var pieces: [(Point, Point, Point, Point)] {
        let p = points, n = p.count
        func at(_ i: Int) -> Point { isClosed ? p[wrap(i, n)] : p[max(0, min(n - 1, i))] }
        return (0 ..< (isClosed ? n : n - 1)).map { i in
            let a = at(i - 1), b = at(i), c = at(i + 1), d = at(i + 2), k = b.distance(to: c) / 3
            return (b, b + (c - a) / max(a.distance(to: c), 1e-6) * k, c - (d - b) / max(b.distance(to: d), 1e-6) * k, c)
        }
    }

    public var path: [Command] {
        [.move(points[0])] + pieces.map { points.count > 2 ? .curve($0.1, $0.2, to: $0.3) : .line($0.3) } + (isClosed ? [.close] : [])
    }

    /// The same curve as plain points, for the styles that bend space.
    func flat(cuts: Int = 6) -> [Point] {
        guard points.count > 2 else { return isClosed ? points + [points[0]] : points }
        return [points[0]] + pieces.flatMap { b, x, y, c in
            (1 ... cuts).map { j in
                let t = Double(j) / Double(cuts), v = 1 - t, start = b * (v * v * v) + x * (3 * v * v * t)
                return start + y * (3 * v * t * t) + c * (t * t * t)
            }
        }
    }
}

/// A measured drawing. Make it once for a finished drawing, and again whenever the line under the finger grows.
public final class Sketch: Sendable {
    public struct Line: Sendable { public let points: [Point]; public let isClosed: Bool }

    public let outlines: [Outline]
    /// Outlines that fill, and those drawn on top as veins. If nothing is closed, everything can fill.
    public let body, veins: [Outline]
    /// The farthest point from the center: its distance, angle and place.
    public let radius, tipAngle: Double
    public let tip: Point
    /// The point nearest the center.
    public let base: Point
    /// The middle of the drawing, and its radius around that middle.
    public let middle: Point
    public let half: Double
    /// Evenly spaced points.
    public let lines: [Line]
    let raw: [[Point]]
    private let step: Double
    /// The same lines with four times the points, for a close look.
    public var fineLines: [Line] { zip(outlines, lines).map { Line(points: resample($0.flat(cuts: 24), every: step / 4), isClosed: $1.isClosed) } }

    /// nil when there is nothing drawn.
    public init?(_ strokes: [[Point]]) {
        raw = strokes.filter { !$0.isEmpty }
        guard !raw.isEmpty else { return nil }
        outlines = raw.map(Outline.init)
        let hasClosed = outlines.contains(where: \.isClosed)
        body = outlines.filter { $0.isClosed || !hasClosed }
        veins = hasClosed ? outlines.filter { !$0.isClosed } : []
        var radius = 0.02, tipAngle = 0.0, tip = Point(0, -0.02), base = outlines[0].points[0], box = Bounds()
        for p in outlines.lazy.flatMap(\.points) {
            if p.length > radius { (radius, tipAngle, tip) = (p.length, atan2(p.y, p.x), p) }
            if p.length < base.length { base = p }
            box.add(p)
        }
        let middle = box.middle, step = max(0.012, radius * 0.06)
        lines = outlines.map { Line(points: resample($0.flat(), every: step), isClosed: $0.isClosed || !hasClosed) }
        half = lines.lazy.flatMap(\.points).reduce(0.03) { max($0, $1.distance(to: middle)) }
        (self.radius, self.tipAngle, self.tip, self.base, self.middle, self.step) = (radius, tipAngle, tip, base, middle, step)
    }
}

/// Ramer-Douglas-Peucker: drops points that sit within tolerance of a straight line.
public func simplify(_ p: ArraySlice<Point>, _ tolerance: Double) -> [Point] {
    guard p.count > 2, let a = p.first, let b = p.last else { return Array(p) }
    let line = b - a, length = line.length
    var worst = 0.0, at = p.startIndex
    for i in p.indices.dropFirst().dropLast() {
        let away = length < 1e-9 ? p[i].distance(to: a) : abs(line.x * (a.y - p[i].y) - (a.x - p[i].x) * line.y) / length
        if away > worst { (worst, at) = (away, i) }
    }
    return worst > tolerance ? simplify(p[...at], tolerance).dropLast() + simplify(p[at...], tolerance) : [a, b]
}

func isClosedLoop(_ p: [Point]) -> Bool {
    guard p.count > 3 else { return false }
    let length = zip(p, p.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) }
    return p[0].distance(to: p[p.count - 1]) < min(0.16, length * 0.12)
}

private func resample(_ p: [Point], every step: Double) -> [Point] {
    var out = [p[0]], at = p[0], need = step
    for next in p.dropFirst() {
        var left = at.distance(to: next)
        while left >= need { at += (next - at) * (need / left); out.append(at); left -= need; need = step }
        need -= left
        at = next
    }
    if out[out.count - 1].distance(to: p[p.count - 1]) > 1e-6 { out.append(p[p.count - 1]) }
    return out
}
