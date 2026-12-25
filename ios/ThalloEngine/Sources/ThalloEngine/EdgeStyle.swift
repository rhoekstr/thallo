import Foundation

/// The finished figure for one drawing, copy count and screen, so it is built once and then only turned.
struct FittedEdges {
    let sketch: Sketch, sides, rounds: Int, width, height: Double
    let scale: Double, middle: Point
    var settled: [Scene.Edges.Segment]?
}

/// Edge of edges: every straight piece of the drawing is replaced by the whole drawing, again and again.
extension Engine {
    private typealias Segment = Scene.Edges.Segment

    /// The longest stroke, simplified to a few straight pieces, running from 0,0 to 1,0. drawn is the same pieces where they were drawn.
    private func motif(_ sketch: Sketch) -> (shape: [Point], drawn: [Point])? {
        var stroke = sketch.raw.reduce(sketch.raw[0]) { $1.count > $0.count ? $1 : $0 }
        guard stroke.count > 1 else { return nil }
        if isClosedLoop(stroke) { // cut a loop at its far side
            var far = 0
            for (i, p) in stroke.enumerated() where p.distance(to: stroke[0]) > stroke[far].distance(to: stroke[0]) { far = i }
            stroke = Array(stroke[...far])
        }
        var tolerance = 0.03, drawn = simplify(stroke[...], tolerance)
        while drawn.count > 7 { tolerance *= 1.25; drawn = simplify(stroke[...], tolerance) }
        if drawn[drawn.count - 1].x < drawn[0].x { drawn.reverse() }
        let a = drawn[0], line = drawn[drawn.count - 1] - a, square = pow(line.length, 2)
        guard square >= 1e-4, drawn.count > 2 else { return nil }
        var shape = drawn.map { let d = $0 - a; return Point(d.x * line.x + d.y * line.y, d.y * line.x - d.x * line.y) / square }
        let tall = shape.reduce(0) { max($0, abs($1.y)) }
        if tall < 0.2 { shape = shape.map { Point($0.x, $0.y * 0.2 / tall) } } // a nearly straight line still needs a bump to grow from
        for _ in 0 ..< 40 { // no piece may be nearly as long as the whole, or it never gets smaller
            guard zip(shape, shape.dropFirst()).contains(where: { $0.distance(to: $1) > 0.72 }) else { break }
            shape = shape.map { Point($0.x * 0.94 + $0.x * 0.06 * ($0.x > 1 || $0.x < 0 ? 0 : 1), $0.y * 0.93) }
        }
        shape[shape.count - 1] = Point(1, 0)
        return (shape, drawn)
    }

    /// A polygon after some rounds, the last one risen by t from flat to full.
    private func build(_ shape: [Point], sides: Int, rounds: Int, _ t: Double) -> [Segment] {
        let pieces = shape.count - 1, angle = fullTurn / Double(sides)
        var segments = (0 ..< sides).map { i in
            let a = Double(i) * angle - .pi / 2 - .pi / Double(sides)
            return Segment(from: .polar(a), to: .polar(a + angle), side: i, part: 0)
        }
        for r in 0 ..< rounds {
            let f = r == rounds - 1 ? t : 1, bumps = (0 ... pieces).map { Point(lerp(Double($0) / Double(pieces), shape[$0].x, f), shape[$0].y * f) }
            var next: [Segment] = []
            next.reserveCapacity(segments.count * pieces)
            for s in segments {
                let line = s.to - s.from
                var at = s.from
                for c in 1 ... pieces {
                    let to = c == pieces ? s.to : s.from + bumps[c].times(line)
                    next.append(Segment(from: at, to: to, side: s.side, part: r > 0 ? s.part : c - 1))
                    at = to
                }
            }
            segments = next
        }
        return segments
    }

    /// nil when the drawing has no corner or curve to build on.
    func edges(_ run: Run) -> (Scene.Edges, rounds: Int)? {
        let (P, k, w, h, U) = (run.growth, run.sketch, run.width, run.height, run.unit)
        guard let (shape, drawn) = motif(k) else { return nil }
        let n = min(run.n, 12), pieces = shape.count - 1, want = 1 + roundUp(run.look.size * 5)
        var rounds = 1, count = n * pieces * pieces
        while rounds < want, Double(count) <= 50000 * run.detail { rounds += 1; count *= pieces }

        var fit: FittedEdges
        if let known = fitted, known.sketch === k, known.sides == n, known.rounds == rounds, known.width == w, known.height == h { fit = known } else {
            var box = Bounds()
            for s in build(shape, sides: n, rounds: rounds, 1) { box.add(s.from) }
            let size = box.size
            fit = FittedEdges(sketch: k, sides: n, rounds: rounds, width: w, height: h, scale: min(w * 0.9 / (size.x == 0 ? 1 : size.x), h * 0.82 / (size.y == 0 ? 1 : size.y)), middle: box.middle)
            fitted = fit
        }
        func edges(_ segments: [Segment]) -> Scene.Edges { Scene.Edges(segments: segments, turn: run.look.turned(run.motion), center: -fit.middle * fit.scale, sides: n, isYoung: false) }

        let isGrown = P >= Double(rounds)
        if isGrown, let settled = fit.settled { return (edges(settled), rounds) }
        let risen = isGrown || P < 1 ? 1 : ease(P - P.rounded(.down))
        var segments = build(shape, sides: n, rounds: min(rounds, Int(P) + 1), risen)
        for i in segments.indices {
            segments[i].from = (segments[i].from - fit.middle) * fit.scale
            segments[i].to = (segments[i].to - fit.middle) * fit.scale
        }
        if isGrown { fit.settled = segments; fitted = fit }
        if P >= 1 { return (edges(segments), rounds) }

        // the drawing itself becomes the first side, then the other sides appear one by one
        let q = ease(P * 2)
        let young = segments.compactMap { s -> Segment? in
            guard s.side == 0 else { return P * 2 - 1 > Double(s.side - 1) / Double(max(1, n - 1)) ? s : nil }
            var s = s
            s.from = drawn[s.part] * U + (s.from - drawn[s.part] * U) * q
            s.to = drawn[s.part + 1] * U + (s.to - drawn[s.part + 1] * U) * q
            return s
        }
        return (Scene.Edges(segments: young, sketchAlpha: 1 - ease(P * 5), sides: n, isYoung: true), rounds)
    }
}
