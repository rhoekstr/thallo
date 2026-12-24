import Foundation

/// Picks colors. In styles that turn, a copy takes the color of the place it passes through and not one of its own, so loops stay short.
struct Paint {
    let look: Look, list: [Color]
    var ramp: Ramp
    private var isTwo: Bool { look.mix == .two }
    private var length: Double { Double(list.count) }

    init(look: Look, list: [Color], ramp: Ramp) { (self.look, self.list, self.ramp) = (look, list, ramp) }

    mutating func blend(_ t: Double) -> Color { ramp.color(list, t) }
    private mutating func step(_ v: Int) -> Color { isTwo ? list[wrap(v, 2)] : blend(Double(v) / length) }
    private func cycles(_ n: Int) -> Double { Double(max(1, roundUp(Double(n) / length))) }
    /// The color of place j of n.
    private mutating func place(_ j: Int, _ n: Int) -> Color { isTwo ? step(j) : blend(Double(j) / Double(n) * cycles(n)) }

    /// Between two places, for something that has moved part of the way from i to the next.
    private mutating func through(_ i: Int, _ n: Int, _ moved: Double, _ at: (inout Paint, Int) -> Color) -> Color {
        let v = wrap(Double(i) + moved, Double(n)), low = Int(v) % n, part = v - v.rounded(.down), first = at(&self, low)
        guard part != 0 else { return first }
        return ramp.color([first, at(&self, (low + 1) % n)], part / 2)
    }

    /// Color by copy and round: the hues go once around the copies, and turn a step with every round.
    /// isMirrored copies sit between two others. twist is the turn each round makes.
    private mutating func spiral(_ i: Int, _ n: Int, _ moved: Double, round: Double, twist: Double = 0, isMirrored: Bool = false) -> Color {
        guard isTwo else { return blend(cycles(n) * (Double(i) + moved + (isMirrored ? 0.5 : 0) + round * twist) / Double(n) - round / length) }
        return through(i, n, moved) { paint, j in
            let low = Int(round.rounded(.down)), part = round - round.rounded(.down), first = paint.step(low + j + (isMirrored ? 1 : 0))
            return part == 0 ? first : paint.ramp.color([first, paint.step(low + 1 + j + (isMirrored ? 1 : 0))], part / 2)
        }
    }

    mutating func copy(_ c: Placed, unit: Double) -> Color {
        let isKaleido = look.style == .kaleido, moved = isKaleido ? c.flip * c.moved : c.moved
        switch look.colorBy {
        case .both:
            if let along = c.along { return blend(3 * along) }
            if look.style == .bloom { return spiral(c.index, c.count, 0, round: log(c.scale / unit) / log(look.growth), twist: look.twist) }
            return spiral(c.index, c.count, moved, round: c.smoothRound ?? Double(c.round), isMirrored: isKaleido && c.flip < 0)
        case .copy:
            return through(c.index, c.count, moved) { isKaleido ? $0.place(2 * $1 + (c.flip < 0 ? 1 : 0), 2 * c.count) : $0.place($1, c.count) }
        case .round, .distance:
            if let along = c.along { return blend(along) }
            return c.smoothRound.map { blend($0 / length) } ?? step(c.round)
        }
    }

    mutating func curve(_ c: Scene.Curves.Curve) -> Color {
        let pairs = Double(max(1, look.copies / 2))
        switch look.colorBy {
        case .both: return c.around.map { blend($0 * (isTwo ? pairs : cycles(look.copies)) - c.round / length) } ?? spiral(c.index, c.count, 0, round: c.round)
        case .copy: return c.around.map { blend($0 * (isTwo ? pairs : 1)) } ?? place(c.index, c.count)
        case .round, .distance: return blend(c.round / length)
        }
    }

    mutating func edge(side: Int, part: Int, of sides: Int, moved: Double) -> Color {
        switch look.colorBy {
        case .both: spiral(side, sides, moved, round: Double(part))
        case .copy: through(side, sides, moved) { $0.isTwo ? $0.step($1) : $0.blend(Double($1) / Double(sides)) }
        case .round, .distance: step(part)
        }
    }
}
