import Foundation

extension Scene.Curves {
    /// Bends the whole drawing through `place`, using every skip-th point.
    fileprivate mutating func bend(_ sketch: Sketch, skip: Int, scale: Double, alpha: Double, round: Double, index: Int = 0, count: Int = 1, around: Double? = nil, _ place: (Point) -> Point) {
        let firstLine = lines.count
        for line in sketch.lines {
            let start = points.count, last = line.points.count - 1
            for i in stride(from: 0, through: last, by: skip) { points.append(place(line.points[i])) }
            if last % skip != 0 { points.append(place(line.points[last])) }
            lines.append(Line(points: start ..< points.count, isClosed: line.isClosed))
        }
        curves.append(Curve(lines: firstLine ..< lines.count, scale: scale, alpha: alpha, round: round, index: index, count: count, around: around))
    }
}

/// A move of the curved plane, z → (az + b) / (b*z + a*).
struct Move {
    var a, b: Point
    static func spin(_ v: Double) -> Move { Move(a: .polar(v / 2), b: .zero) }
    static func slide(_ d: Double) -> Move { Move(a: Point(cosh(d / 2), 0), b: Point(sinh(d / 2), 0)) }
    /// Does other first.
    func after(_ other: Move) -> Move {
        func flip(_ q: Point) -> Point { Point(q.x, -q.y) }
        return Move(a: a.times(other.a) + b.times(flip(other.b)), b: a.times(other.b) + b.times(flip(other.a)))
    }
    func callAsFunction(_ p: Point) -> Point {
        let top = Point(a.x * p.x - a.y * p.y + b.x, a.x * p.y + a.y * p.x + b.y), low = Point(b.x * p.x + b.y * p.y + a.x, b.x * p.y - b.y * p.x - a.y)
        return Point(top.x * low.x + top.y * low.y, top.y * low.x - top.x * low.y) / (low.x * low.x + low.y * low.y)
    }
    /// How large a tile looks after this move.
    var shrink: Double { 1 / (a.x * a.x + a.y * a.y) }
}

/// A tiling of the curved plane by p-sided tiles, where equal tiles look smaller and smaller toward the rim.
struct Plane {
    /// From the middle of a tile to the middle of a side.
    let radius: Double
    private(set) var tiles: [(move: Move, depth: Int)] = [(.spin(0), 0)]
    var depth: Int { tiles[tiles.count - 1].depth }

    init(sides p: Int) {
        let around = [3: 8, 4: 5, 5: 4, 6: 4][p] ?? 3
        radius = acosh(cos(.pi / Double(around)) / sin(.pi / Double(p)))
        struct Spot: Hashable { let x, y: Int }
        func spot(_ m: Move) -> Spot { let c = m(.zero); return Spot(x: roundUp(c.x * 700), y: roundUp(c.y * 700)) }
        let steps = (0 ..< p).map { Move.spin(Double($0) * fullTurn / Double(p)) }, across = Move.slide(2 * radius), back = Move.spin(.pi)
        var seen: Set = [spot(tiles[0].move)], row = tiles, d = 1
        while d < 16, !row.isEmpty, tiles.count < 900 {
            var next: [(move: Move, depth: Int)] = []
            for tile in row {
                for step in steps {
                    let t = tile.move.after(step).after(across).after(back)
                    if !seen.contains(spot(t)), t.shrink >= 0.006 { seen.insert(spot(t)); next.append((t, d)) }
                }
            }
            tiles += next
            row = next
            d += 1
        }
    }
}

/// The two styles that bend space, so every copy is a different shape.
extension Engine {
    /// Infinite disk. Flying one tile over brings back the same picture.
    func disk(_ run: Run) -> (Scene.Curves, rounds: Int) {
        let (look, P, z, k, p, A) = (run.look, run.growth, run.motion, run.sketch, run.n, run.angle)
        let plane = planes[p] ?? Plane(sides: p)
        planes[p] = plane
        let r = plane.radius, rim = min(run.width, run.height) * 0.485, odd = p % 2 == 1 ? Double.pi / Double(p) : 0
        let flown = z * Look.flight, e = flown - Double(roundUp(flown)), view = Move.spin(-odd / 2).after(.slide(2 * r * e)).after(.spin(odd * (e + 0.5)))
        let size = lerp(run.unit / rim, tanh(r / 2) * (0.62 + 0.8 * look.size) / k.radius, ease(P)), lean = look.twist * A * ease(P), late = min(1, 7 / Double(plane.depth))
        var out = Scene.Curves()
        for (move, m) in plane.tiles {
            let grown = m > 0 && z == 0 ? ease(P - 1 - Double(m - 1) * late) : 1, tile = view.after(move), pixels = tile.shrink * size * k.radius * rim
            guard grown > 0, pixels >= 1.3 else { continue }
            let round = atanh(min(0.9999, tile(.zero).length)) / r, skip = pixels < 7 ? 5 : pixels < 16 ? 3 : pixels < 40 ? 2 : 1
            for i in 0 ..< p {
                guard let t = m > 0 || z != 0 ? Double(i) * A : run.sweep(i, p, A) else { continue }
                let turn = Point.polar(t + lean, size * grown)
                func place(_ q: Point) -> Point { tile(q.times(turn)) * rim }
                let middle = place(k.tip * 0.6)
                out.bend(k, skip: skip, scale: tile.shrink * size * rim * grown, alpha: grown, round: round, around: atan2(middle.y, middle.x) / fullTurn, place)
            }
        }
        out.curves.reverse()
        return (out, 1 + min(7, plane.depth))
    }

    /// Two whirlpools: rows of copies wind out of one point and into the other, with the drawing itself in the middle.
    func whirl(_ run: Run) -> (Scene.Curves, rounds: Int) {
        let (look, P, z, k, w, h, U) = (run.look, run.growth, run.motion, run.sketch, run.width, run.height, run.unit)
        let n = max(4, run.n), A = fullTurn / Double(n), isTall = h > w * 1.15, R = max(w, h) / 2 * 0.618, gap = 0.92 * A
        let size = A * (0.3 + 0.52 * look.size) / k.half, f = z - z.rounded(.down), rows = Int((4.6 / gap).rounded(.up)), opening = ease(P)
        var out = Scene.Curves()
        for m in -rows ... rows {
            for i in 0 ..< n {
                let c = 2 * i > n ? i - n : i, isFirst = m == 0 && i == 0
                let p = isFirst || z != 0 ? 1 : ease(P - min(8, Double(abs(m)) * 0.8 + Double(abs(c)) * 0.6))
                guard p > 0 else { continue }
                let round = Double(m) + f, u = round * gap, v = (Double(c) + round * look.twist) * A, g = size * p, isOpening = isFirst && z == 0
                func place(_ q: Point) -> Point {
                    var a = q - k.middle
                    if isTall { a = Point(a.y, -a.x) }
                    let e = Point.polar(v + a.y * g, exp(u + a.x * g)), under = (e.x + 1) * (e.x + 1) + e.y * e.y, d = under == 0 ? 1e-9 : under
                    var r = Point((e.x * e.x + e.y * e.y - 1) / d * R, 2 * e.y / d * R)
                    if isTall { r = Point(-r.y, r.x) }
                    return isOpening && opening < 1 ? q * U + (r - q * U) * opening : r
                }
                let e = Point.polar(v, exp(u)), s = g * 2 * exp(u) / ((e.x + 1) * (e.x + 1) + e.y * e.y) * R, span = s * k.half
                if place(k.middle).length > run.reach + span * 2.2 || span > max(w, h) * 1.6 || span < 1 { continue }
                out.bend(k, skip: span < 7 ? 5 : span < 16 ? 3 : span < 40 ? 2 : 1, scale: isOpening ? lerp(U, s, opening) : s, alpha: p, round: round, index: i, count: n, place)
            }
        }
        return (out, 1 + min(8, rows))
    }
}
