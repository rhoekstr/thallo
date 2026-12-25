import Foundation

/// Turns a drawing and a look into a scene. Pure math: the same input always gives the same scene.
/// It remembers slow results between frames, so keep one, and use it from one thread at a time.
public final class Engine {
    public let design: Design
    /// How many tiny copies the busiest styles may draw, as a part of the most. Below 1 is for small screens and slow chips.
    public let detail: Double
    private var ramp = Ramp()
    var planes: [Int: Plane] = [:]
    var fitted: FittedEdges?

    public init(design: Design, detail: Double = 1) { (self.design, self.detail) = (design, detail) }

    /// - Parameters:
    ///   - growth: rounds grown. 0 is only the drawing, and the scene's `rounds` is fully grown.
    ///   - motion: how far the finished piece has moved. It rises by `roundsPerSecond` once grown.
    ///   - bolder: multiplies the line weight.
    ///   - zoom: how close the camera will be. Nothing moves, but the smallest copies appear and lines are drawn finer.
    ///   - bendsLines: false leaves out the points of curved styles, for drawing code that bends them on the graphics chip.
    public func scene(_ sketch: Sketch, _ look: Look, growth: Double, motion: Double = 0, bolder: Double = 1, zoom: Double = 1, width: Double, height: Double, bendsLines: Bool = true) -> Scene {
        let palette = design.palette(look), list = design.stops(look), pen = (design.pens[look.pen] ?? 3.2) * bolder, fills = look.pen == .fill
        let run = Run(sketch: sketch, look: look, width: width, height: height, growth: growth, motion: motion, zoom: zoom, detail: detail, bendsLines: bendsLines)
        let isFar = look.colorBy == .distance
        var paint = Paint(look: look, list: list, ramp: ramp)
        defer { ramp = paint.ramp }

        func finish(_ content: Scene.Content, rounds: Int, isFilled: Bool = fills) -> Scene {
            let speed = motion / (look.period * Double(max(1, roundUp(4 / look.period))))
            let colors = isFar ? (0 ... 48).map { paint.blend(Double($0) / 48 * (look.rainbow != .off ? 1.15 : 1.5) - speed) } : []
            return Scene(content: content, rounds: rounds, colorBy: look.colorBy, isFilled: isFilled, palette: palette, gradient: isFar ? .init(colors: colors, reach: run.reach) : nil, unit: run.unit)
        }

        switch look.style {
        case .edges:
            guard let (figure, rounds) = self.edges(run) else { break } // a dot or a straight line has no edges to build on
            var edges = figure
            edges.lineWidth = lerp(pen, pen * 0.55, ease(growth - 1))
            let parts = 1 + (edges.segments.lazy.map(\.part).max() ?? 0), moved = look.turned(motion) / (fullTurn / Double(edges.sides))
            edges.colors = (0 ..< edges.sides).map { side in (0 ..< parts).map { isFar ? .white : paint.edge(side: side, part: $0, of: edges.sides, moved: edges.isYoung ? 0 : moved) } }
            edges.sketchColor = edges.colors[0][0]
            let isYoung = edges.isYoung
            return finish(.edges(edges), rounds: rounds, isFilled: fills && !isYoung)
        case .disk, .whirl:
            let (bent, rounds) = look.style == .disk ? disk(run) : whirl(run)
            var curves = bent
            for i in curves.curves.indices {
                let c = curves.curves[i]
                curves.curves[i].color = isFar ? .white : paint.curve(c)
                curves.curves[i].lineWidth = clamp(pen * pow(c.scale / run.unit, 0.75), 0.5 / zoom, fills ? 6 : pen * 1.7) * (fills ? 0.6 : 1)
            }
            return finish(.curves(curves), rounds: rounds)
        default: break
        }

        let (placed, rounds) = switch look.style {
        case .kaleido: kaleido(run)
        case .shrink: shrink(run)
        case .sunflower: sunflower(run)
        case .branches: branches(run)
        case .dragon: dragon(run)
        default: bloom(run)
        }
        let power = look.style == .sunflower || look.style == .dragon ? 0.45 : 0.75, thinner = fills && look.style == .sunflower ? 0.6 : 1
        var copies: [Scene.Copy] = []
        copies.reserveCapacity(placed.count)
        for c in placed where abs(c.x) < width / 2 + sketch.radius * c.scale && abs(c.y) < height / 2 + sketch.radius * c.scale {
            let line = clamp(pen * pow(c.scale / run.unit, power), 0.6 / zoom, fills ? 8 : pen * 1.7) * thinner / c.scale
            copies.append(.init(x: c.x, y: c.y, scale: c.scale, rotation: c.rotation, flip: c.flip, alpha: c.alpha, lineWidth: line, color: isFar ? .white : paint.copy(c, unit: run.unit)))
        }
        return finish(.copies(copies), rounds: rounds)
    }

    /// The same, grown exactly as far as it grows on screen. At rest, the two bent styles can stop just short of full size.
    public func finished(_ sketch: Sketch, _ look: Look, motion: Double = 0, bolder: Double = 1, zoom: Double = 1, width: Double, height: Double, bendsLines: Bool = true) -> Scene {
        let canStopShort = motion == 0 && (look.style == .disk || look.style == .whirl)
        let growth = canStopShort ? Double(scene(sketch, look, growth: 1e6, width: width, height: height, bendsLines: false).rounds) : 1e6
        return scene(sketch, look, growth: growth, motion: motion, bolder: bolder, zoom: zoom, width: width, height: height, bendsLines: bendsLines)
    }
}

/// What every style is given.
struct Run {
    let sketch: Sketch, look: Look
    let width, height, growth, motion, zoom, detail: Double
    let bendsLines: Bool
    var n: Int { look.copies }
    var angle: Double { fullTurn / Double(look.copies) }
    var unit: Double { min(width, height) / 2 }
    /// From the middle of the screen to a corner.
    var reach: Double { hypot(width, height) / 2 }

    /// Copy i of n swinging into place as the first round opens. nil until it starts.
    func sweep(_ i: Int, _ n: Int, _ angle: Double) -> Double? {
        guard i > 0 else { return 0 }
        let p = ease(growth * (Double(n) + 1.5) - Double(i))
        return p > 0 ? lerp(Double(i - 1) * angle, Double(i) * angle, p) : nil
    }
}

/// A copy before it has a color: copy index of count, in a round.
struct Placed {
    var x, y, scale, rotation: Double
    var flip = 1.0
    var round = 0, index, count: Int
    var alpha: Double
    /// How far it has moved toward the next place, as a part of the step between two.
    var moved = 0.0
    /// A round that is not whole, and a place along a line from 0 to 1, for the styles that have them.
    var smoothRound, along: Double?
}
