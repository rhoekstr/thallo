import Foundation
import Testing
@testable import ThalloEngine

/// Within the tolerance in docs/ENGINE.md.
private func near(_ got: Double, _ want: Double?, _ what: String, _ floor: Double = 0.01, _ at: SourceLocation = #_sourceLocation) {
    guard let want else { Issue.record("The fixture has no \(what)", sourceLocation: at); return }
    #expect(abs(got - want) <= max(floor, abs(want) * 1e-4), "\(what)", sourceLocation: at)
}
private func near(_ got: Point, _ want: Point, _ what: String, _ floor: Double = 0.01, _ at: SourceLocation = #_sourceLocation) {
    near(got.x, want.x, what + " x", floor, at); near(got.y, want.y, what + " y", floor, at)
}
private func sameAngle(_ got: Double, _ want: Double, _ what: String, _ at: SourceLocation = #_sourceLocation) {
    let d = wrap(got - want, fullTurn)
    #expect(min(d, fullTurn - d) <= 0.0002, "\(what): got \(got), want \(want)", sourceLocation: at)
}
private func sameColor(_ got: RGB, _ want: RGB, _ what: String, _ at: SourceLocation = #_sourceLocation) {
    let off = [16, 8, 0].map { abs(Int(got.value >> $0 & 255) - Int(want.value >> $0 & 255)) }.max()!
    #expect(off <= 1, "\(what): got \(got), want \(want)", sourceLocation: at)
}

@Suite struct FixtureTests {
    @Test func sketch() throws {
        let k = try #require(Sketch(Fixtures.all.strokes)), want = Fixtures.all.sketch
        near(k.radius, want.radius, "radius", 1e-4); near(k.tipAngle, want.tipAngle, "tip angle", 2e-4); near(k.half, want.half, "half", 1e-4)
        near(k.tip, want.tip, "tip", 1e-4); near(k.base, want.base, "base", 1e-4); near(k.middle, want.middle, "middle", 1e-4)
        #expect(k.outlines.map(\.svg).joined() == want.path)
        #expect(k.lines.map(\.points.count) == want.linePointCounts)
    }

    @Test(arguments: Fixtures.all.scenes) func scene(_ entry: Fixtures.Entry) throws {
        let sketch = try #require(Sketch(Fixtures.all.strokes)), engine = Engine(design: Fixtures.design)
        var look = Fixtures.design.defaults
        (look.style, look.copies, look.rainbow, look.colorBy, look.mix) = (entry.mode, entry.copies, .full, entry.colorBy, entry.mix)
        near(look.period, entry.period, "period", 1e-4); near(look.loopLength, entry.loop, "loop", 1e-4)
        for moment in entry.cases {
            let scene = engine.scene(sketch, look, growth: moment.progress, motion: moment.z, zoom: entry.zoom ?? 1, width: entry.width, height: entry.height)
            if moment.name == "grown" { #expect(scene.rounds == entry.rounds) }
            check(scene, moment)
        }
    }

    private func check(_ scene: Scene, _ want: Fixtures.Moment) {
        let name = want.name, sums = want.sum.values
        switch (scene.content, want.kind) {
        case (.copies(let all), "copies"):
            #expect(all.count == want.count, "\(name)")
            guard all.count == want.count else { return }
            let floor = 0.01 * Double(want.count)
            near(all.reduce(0) { $0 + $1.x }, sums[0], "\(name) sum x", floor); near(all.reduce(0) { $0 + $1.y }, sums[1], "\(name) sum y", floor)
            near(all.reduce(0) { $0 + $1.scale }, sums[2], "\(name) sum scale", floor)
            for w in want.sample {
                let c = all[w.i], at = "\(name) copy \(w.i)"
                near(c.x, w.x, at + " x"); near(c.y, w.y, at + " y"); near(c.scale, w.scale, at + " scale"); near(c.alpha, w.alpha, at + " alpha")
                sameAngle(c.rotation, w.rotation!, at + " rotation"); #expect(c.flip == w.flip, "\(at)")
                near(c.lineWidth * c.scale, w.lineWidth, at + " line width"); sameColor(c.color, w.color, at)
            }
        case (.curves(let all), "curves"):
            #expect(all.curves.count == want.count, "\(name)"); #expect(all.points.count == want.points, "\(name) points")
            guard all.curves.count == want.count else { return }
            let sum = all.points.reduce(Point.zero, +)
            near(sum, Point(sums[0], sums[1]), "\(name) sum", 0.01 * Double(all.points.count))
            for w in want.sample {
                let c = all.curves[w.i], line = all.points[all.lines[c.lines.lowerBound].points], at = "\(name) curve \(w.i)"
                near(line.first!, w.first!, at + " first"); near(line.last!, w.last!, at + " last"); near(c.scale, w.scale, at + " scale")
                near(c.lineWidth, w.lineWidth, at + " line width"); near(c.alpha, w.alpha, at + " alpha"); sameColor(c.color, w.color, at)
            }
        case (.edges(let all), "segments"):
            #expect(all.segments.count == want.count, "\(name)")
            guard all.segments.count == want.count else { return }
            near(all.lineWidth, want.lineWidth, "\(name) line width"); sameAngle(all.turn, want.turn!, "\(name) turn")
            let from = all.segments.reduce(Point.zero) { $0 + $1.from }, to = all.segments.reduce(Point.zero) { $0 + $1.to }, floor = 0.01 * Double(want.count)
            near(from, Point(sums[0], sums[1]), "\(name) sum from", floor); near(to, Point(sums[2], sums[3]), "\(name) sum to", floor)
            for w in want.sample {
                let s = all.segments[w.i], at = "\(name) segment \(w.i)", p = w.p!
                near(s.from, Point(p[0], p[1]), at + " from"); near(s.to, Point(p[2], p[3]), at + " to")
                #expect(s.side == w.side && s.part == w.part, "\(at)"); sameColor(all.color(s), w.color, at)
            }
        default: Issue.record("\(name) gave the wrong kind of scene")
        }
    }
}

@Suite struct SharedDataTests {
    @Test func design() {
        let d = Fixtures.design
        #expect(d.themes.count == 11); #expect(d.themes.values.allSatisfy { $0.dark.count == 7 && $0.light?.count ?? 7 == 7 })
        #expect(d.themeOrder == ["blue", "green", "teal", "violet", "rose", "morass", "amber", "scholar", "slate", "neon", "phosphor"])
        #expect(Set(d.styles) == Set(Style.allCases)); #expect(d.names.styles.count == Style.allCases.count); #expect(d.pens.count == Pen.allCases.count)
    }

    /// Saved looks keep the web app's names, so both apps could read the same one.
    @Test(arguments: Rainbow.allCases) func lookSurvivesSaving(_ rainbow: Rainbow) throws {
        var look = Fixtures.design.defaults
        look.rainbow = rainbow
        let saved = try JSONEncoder().encode(look)
        #expect(try JSONDecoder().decode(Look.self, from: saved) == look)
        let keys = try #require(JSONSerialization.jsonObject(with: saved) as? [String: Any])
        #expect(Set(keys.keys) == ["mode", "n", "size", "tw", "theme", "rain", "ground", "mix", "by", "pen"])
    }
}

@Suite struct PromiseTests {
    static let drawings = [Fixtures.all.strokes] + Fixtures.starters.starters

    /// Copy 0 of round 0 sits exactly on the user's lines when growth begins.
    @Test(arguments: Style.allCases) func beginsOnTheDrawing(_ style: Style) throws {
        for strokes in Self.drawings {
            let sketch = try #require(Sketch(strokes))
            var look = Fixtures.design.defaults
            look.style = style
            let scene = Engine(design: Fixtures.design).scene(sketch, look, growth: 0, width: 402, height: 874), U = scene.unit
            switch scene.content {
            case .copies(let all):
                #expect(all.filter { $0.alpha > 0 }.count == 1)
                let c = all[0]
                near(Point(c.x, c.y), .zero, "place", 1e-9); near(c.scale, U, "scale", 1e-9); sameAngle(c.rotation, 0, "rotation")
            case .curves(let all):
                #expect(all.curves.count == 1)
                for (line, drawn) in zip(all.lines, sketch.lines) { for (a, b) in zip(all.points[line.points], drawn.points) { near(a, b * U, "point", 1e-6) } }
            case .edges(let all): #expect(all.sketchAlpha == 1)
            }
        }
    }

    /// One full loop later, every style is back where it began.
    @Test(arguments: Style.allCases) func loops(_ style: Style) throws {
        let sketch = try #require(Sketch(Fixtures.starters.starters[0])), engine = Engine(design: Fixtures.design)
        var look = Fixtures.design.defaults
        look.style = style
        func spots(_ z: Double) -> [Point] {
            let scene = engine.scene(sketch, look, growth: 40, motion: z, width: 402, height: 874)
            let spots: [Point] = switch scene.content {
            case .copies(let all): all.map { Point($0.x, $0.y) + sketch.middle.times(.polar($0.rotation, $0.scale)) }
            case .curves(let all): all.points
            case .edges(let all): all.segments.map { all.center + ($0.from - all.center).times(.polar(all.turn)) }
            }
            return spots.filter { abs($0.x) < 190 && abs($0.y) < 420 }.map { Point(fixed($0.x, 1), fixed($0.y, 1)) }
        }
        let start = spots(0.2), end = Set(spots(0.2 + look.loopLength))
        #expect(!start.isEmpty)
        let lost = start.filter { p in !end.contains(p) && ![-0.1, 0, 0.1].contains { x in [-0.1, 0, 0.1].contains { end.contains(Point(fixed(p.x + x, 1), fixed(p.y + $0, 1))) } } }
        #expect(lost.isEmpty, "\(lost.count) of \(start.count) moved")
    }

    /// A tap, a short dash and an empty page all work in every style.
    @Test(arguments: Style.allCases) func tinyDrawings(_ style: Style) throws {
        #expect(Sketch([]) == nil); #expect(Sketch([[]]) == nil)
        for strokes in [[[Point(0.1, 0.1)]], [[Point.zero, Point(0.02, 0)]], [[Point.zero, Point(0.5, 0)]], [[Point.zero, Point.zero]]] {
            var look = Fixtures.design.defaults
            look.style = style
            for (growth, motion) in [(0.0, 0.0), (0.5, 0), (2.3, 0), (40, 0.7)] {
                let scene = Engine(design: Fixtures.design).scene(try #require(Sketch(strokes)), look, growth: growth, motion: motion, width: 320, height: 568)
                if case .copies(let all) = scene.content { #expect(all.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.scale > 0 && $0.lineWidth.isFinite }) }
                if case .curves(let all) = scene.content { #expect(all.points.allSatisfy { $0.x.isFinite && $0.y.isFinite }) }
            }
        }
    }
}
