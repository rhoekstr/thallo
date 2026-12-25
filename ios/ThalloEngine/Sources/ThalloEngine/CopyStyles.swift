import Foundation

/// The six styles that repeat the drawing whole. Copy 0 of round 0 is always the drawing itself, exactly where it was drawn.
extension Engine {
    typealias Copies = (placed: [Placed], rounds: Int)

    func bloom(_ run: Run) -> Copies {
        let (look, P, z, U, R) = (run.look, run.growth, run.motion, run.unit, run.sketch.radius)
        let g = look.growth, twist = look.twistAngle, whole = z.rounded(.down)
        func rounds(_ reach: Double) -> Int { Int(clamp((log(reach) / log(g)).rounded(.up), 0, 40)) }
        let up = rounds(run.reach * (look.pen == .fill ? 1.8 : 1.35) / (R * U)), last = max(up, rounds(R * U / 4)), down = rounds(R * U * run.zoom / 4)
        var out: [Placed] = []
        for m in stride(from: up, through: -down - (z > 0 ? 1 : 0), by: -1) {
            let p = m != 0 && z == 0 ? ease(P - Double(min(abs(m), last))) : 1
            guard p > 0 else { continue }
            let q = Double(m) - Double(m.signum()) * (1 - p) + z - whole
            // lines near the center stay on screen however large they get, so the largest round fades out before it goes
            let alpha = m == 0 ? 1 : z > 0 && m == up ? 1 - (z - whole) : p
            for i in 0 ..< run.n {
                guard let r = m != 0 ? Double(i) * run.angle : run.sweep(i, run.n, run.angle) else { continue }
                out.append(Placed(x: 0, y: 0, scale: U * pow(g, q), rotation: r + q * twist, round: m - Int(whole), index: i, count: run.n, alpha: alpha))
            }
        }
        return (out, 1 + last) // the extra rounds of a close look come with the last one, so the count stays the same
    }

    func kaleido(_ run: Run) -> Copies {
        let (look, P, U, R, n, A) = (run.look, run.growth, run.unit, run.sketch.radius, run.n, run.angle)
        let s = lerp(U, max(U * (0.22 + 1.2 * look.size), 34 / R), ease(P)), D = R * s * 1.72, isSquare = n == 4 || n == 8
        let turn = look.turned(run.motion), spin = look.twistAngle * ease(P) + turn
        let span = 2 * (Int(((run.reach + R * s) / D).rounded(.up)) + 1)
        var tiles: [(x: Double, y: Double, ring: Int)] = []
        for a in -span ... span {
            for b in -span ... span {
                let x = isSquare ? Double(a) * D : (Double(a) + Double(b) / 2) * D, y = isSquare ? Double(b) * D : Double(b) * D * 3.0.squareRoot() / 2
                if abs(x) < run.width / 2 + R * s, abs(y) < run.height / 2 + R * s { tiles.append((x, y, roundUp(hypot(x, y) / D))) }
            }
        }
        let far = tiles.lazy.map(\.ring).max() ?? 0
        var out: [Placed] = []
        for ring in stride(from: far, through: 0, by: -1) {
            let m = Double(ring), p = ring > 0 ? ease(P - m) : 1
            guard p > 0 else { continue }
            let outward = ring > 0 ? (m - 1 + p) / m : 1
            for tile in tiles where tile.ring == ring {
                for i in 0 ..< n {
                    for (k, flip) in [1.0, -1].enumerated() {
                        let j = 2 * i + k, opening = ring > 0 ? 1 : ease(P * (2 * Double(n) + 1.5) - Double(j))
                        if j > 0, opening <= 0 { continue }
                        let r = ring > 0 || k > 0 ? Double(i) * A : run.sweep(j, 2 * n, A / 2) ?? 0
                        out.append(Placed(x: tile.x * outward, y: tile.y * outward, scale: s, rotation: r + flip * spin, flip: flip, round: ring, index: i, count: n, alpha: ring > 0 ? p : j > 0 ? opening : 1, moved: turn / A))
                    }
                }
            }
        }
        return (out, 1 + far)
    }

    func shrink(_ run: Run) -> Copies {
        let (look, P, k, n, A) = (run.look, run.growth, run.sketch, run.n, run.angle)
        let q = 0.2 + 0.42 * look.size, turn = look.turned(run.motion)
        var nodes = 1, levels = 0, total = 1
        while levels < 6, Double((total + nodes * n) * n) < 8000 * run.detail, pow(q, Double(levels + 1)) > 0.008 { nodes *= n; total += nodes; levels += 1 }
        let reach = (0 ... levels).reduce(0) { $0 + pow(q, Double($1)) }, full = min(run.width * 0.47, run.height * 0.44) / (k.radius * reach)
        struct Node { let x, y, scale, rotation: Double; let branch: Int }
        var out: [Placed] = [], row = [Node(x: 0, y: 0, scale: lerp(run.unit, full, ease(P)), rotation: turn, branch: 0)]
        for m in 0 ... levels where P > Double(m) - 1e-9 {
            let p = m > 0 ? ease(P - Double(m)) : 1
            guard p > 0 else { break }
            var next: [Node] = []
            for o in row {
                for i in 0 ..< n {
                    let settled = o.rotation + Double(i) * A
                    guard let r = m > 0 || turn != 0 ? settled : run.sweep(i, n, A) else { continue }
                    let branch = m > 0 ? o.branch : i
                    out.append(Placed(x: o.x, y: o.y, scale: o.scale * p, rotation: r, round: m, index: branch, count: n, alpha: p, moved: turn / A))
                    guard m < levels else { continue }
                    let t = settled + k.tipAngle
                    next.append(Node(x: o.x + cos(t) * k.radius * o.scale, y: o.y + sin(t) * k.radius * o.scale, scale: o.scale * q, rotation: settled + look.twistAngle + turn, branch: branch))
                }
            }
            row = next
        }
        return (out, 1 + levels)
    }

    /// Seeds pushed out from the middle, each turned by the golden angle from the last. 13 steps later the pattern repeats.
    func sunflower(_ run: Run) -> Copies {
        let (look, P, z, k) = (run.look, run.growth, run.motion, run.sketch)
        let count = 30 * run.n, c = run.reach * 1.06 / Double(count).squareRoot(), golden = fullTurn * (1 - 1 / 1.6180339887)
        let turn = golden + 0.12 * sin(look.twist * fullTurn), grown = z * Look.seeds, whole = grown.rounded(.down)
        let back = 13 * turn - fullTurn * Double(roundUp(13 * turn / fullTurn))
        var out: [Placed] = []
        for i in stride(from: count, through: 0, by: -1) {
            let v = Double(i) + grown - whole, p = z != 0 || i == 0 ? 1 : ease(P - 1 - 7 * (Double(i) / Double(count)).squareRoot())
            guard p > 0 else { continue }
            let outward = (v / Double(count)).squareRoot(), j = i - Int(whole), a = Double(j) * turn + back / 13 * grown, q = z != 0 || i > 0 ? 1 : ease(P)
            let s = lerp(run.unit, c * (0.75 + 1.3 * look.size) * (0.6 + 0.6 * outward) * min(1, 0.5 + v * 0.25) / k.half * p, q), r = (a + .pi / 2) * q
            let at = Point.polar(a, c * v.squareRoot()) - k.middle.times(.polar(r, s * q))
            out.append(Placed(x: at.x, y: at.y, scale: s, rotation: r, index: wrap(j, 13), count: 13, alpha: p, smoothRound: outward * 8))
        }
        return (out, 9)
    }

    /// The drawing goes out in every direction, and two smaller ones fork from every tip.
    func branches(_ run: Run) -> Copies {
        let (look, P, z, k, n) = (run.look, run.growth, run.motion, run.sketch, run.n)
        let q = 0.35 + 0.4 * look.size, fork = look.twist * .pi, turn = look.turned(z), moved = turn / run.angle
        var levels = 0
        while levels < 8, Double(n * (1 << (levels + 2) - 1)) < 5000 * run.detail, pow(q, Double(levels + 1)) > 0.012 { levels += 1 }
        let full = min(run.width * 0.48, run.height * 0.44) / (k.radius + k.tip.distance(to: k.base) * q / (1 - q) * 0.94)
        func sway(_ m: Int) -> Double { let m = Double(m) * 0.7; return 0.1 * (sin(2 * fullTurn * z / look.period - m) + sin(m)) }
        struct Limb { let at: Point; let scale, rotation: Double; let branch: Int }
        var out: [Placed] = [], row = (0 ..< n).compactMap { i in
            (turn != 0 ? Double(i) * run.angle : run.sweep(i, n, run.angle)).map { Limb(at: .zero, scale: lerp(run.unit, full, ease(P)), rotation: $0 + turn, branch: i) }
        }
        for m in 0 ... levels {
            let p = m > 0 ? ease(P - Double(m)) : 1, grown = m < levels ? ease(P - Double(m) - 1) : 0
            guard p > 0 else { break }
            var next: [Limb] = []
            for o in row {
                out.append(Placed(x: o.at.x, y: o.at.y, scale: o.scale, rotation: o.rotation, round: m, index: o.branch, count: n, alpha: p, moved: moved))
                guard grown > 0 else { continue }
                let tip = o.at + k.tip.times(.polar(o.rotation, o.scale)), s = o.scale * q * grown
                for side in [-1.0, 1] {
                    let r = o.rotation + side * fork + sway(m + 1)
                    next.append(Limb(at: tip - k.base.times(.polar(r, s)), scale: s, rotation: r, branch: o.branch))
                }
            }
            row = next
        }
        return (out, 1 + levels)
    }

    /// Fold a strip of paper in half again and again, then open every fold to a right angle. Each round is the whole body so far,
    /// swung out from its own tip, so the copies always join end to end.
    func dragon(_ run: Run) -> Copies {
        let (look, P, k, w, h) = (run.look, run.growth, run.sketch, run.width, run.height)
        let rounds = [3: 3, 4: 4, 5: 5, 6: 6, 8: 7, 12: 8][run.n] ?? 7, along = run.motion / look.period
        let bend = .pi / 2 + 0.66 * sin(look.twist * fullTurn) - 0.2 * (1 - cos(fullTurn * along)) / 2
        let now = min(rounds, Int(P) + 1), length = max(0.02, k.tip.distance(to: k.base)), lie = atan2(k.tip.y - k.base.y, k.tip.x - k.base.x)
        var p = [k.base, k.tip]
        for m in 1 ... now {
            let end = p[p.count - 1], turn = Point.polar((.pi - bend) * (m == now ? ease(P - Double(m) + 1) : 1))
            for j in stride(from: p.count - 2, through: 0, by: -1) { p.append(end + (p[j] - end).times(turn)) }
        }
        var box = Bounds()
        p.forEach { box.add($0) }
        let fit = min(w * 0.88 / max(length, box.size.x), h * 0.76 / max(length, box.size.y)), f = lerp(min(run.unit, fit), fit, ease(P / 3)), q = ease(P / 1.5)
        let center = box.middle * q, s = f * lerp(1, 0.55 + 0.9 * look.size, q), middle = (k.base + k.tip) / 2, half = 1 << (now - 1), whole = 1 << rounds
        let out = (0 ..< p.count - 1).map { i in
            let d = p[i + 1] - p[i], r = i > 0 ? atan2(d.y, d.x) - lie : 0, at = ((p[i] + p[i + 1]) / 2 - center) * f - middle.times(.polar(r, s))
            return Placed(x: at.x, y: at.y, scale: s, rotation: r, index: i, count: whole, alpha: i >= half ? ease((P - Double(now) + 1) * 2) : 1, along: Double(i) / Double(whole) - along)
        }
        return (out, rounds)
    }
}
