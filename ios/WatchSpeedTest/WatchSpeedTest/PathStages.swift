import SwiftUI
import ThalloEngine

/// The drawing as paths, shared by the two methods that draw with them.
struct Shapes {
    let all, body, veins: CGPath
    init(_ sketch: Sketch) { (all, body, veins) = (Self.path(sketch.outlines), Self.path(sketch.body), Self.path(sketch.veins)) }
    private static func path(_ outlines: [Outline]) -> CGPath {
        let path = CGMutablePath()
        for command in outlines.flatMap(\.path) {
            switch command {
            case .move(let p): path.move(to: CGPoint(p))
            case .line(let p): path.addLine(to: CGPoint(p))
            case .curve(let a, let b, let to): path.addCurve(to: CGPoint(to), control1: CGPoint(a), control2: CGPoint(b))
            case .close: path.closeSubpath()
            }
        }
        return path
    }
}

extension CGPoint { init(_ p: ThalloEngine.Point) { self.init(x: p.x, y: p.y) } }
extension RGB {
    var parts: (red: Double, green: Double, blue: Double) { (Double(value >> 16 & 255) / 255, Double(value >> 8 & 255) / 255, Double(value & 255) / 255) }
    var color: Color { let c = parts; return Color(.sRGB, red: c.red, green: c.green, blue: c.blue) }
    func cgColor(_ alpha: Double = 1) -> CGColor { let c = parts; return CGColor(srgbRed: c.red, green: c.green, blue: c.blue, alpha: alpha) }
}
extension ThalloEngine.Scene.Copy {
    var transform: CGAffineTransform {
        let a = cos(rotation) * scale, b = sin(rotation) * scale
        return CGAffineTransform(a: a * flip, b: b * flip, c: -b, d: a, tx: x, ty: y)
    }
}
extension ThalloEngine.Scene.Curves {
    func path(_ curve: Curve) -> CGPath {
        let path = CGMutablePath()
        for line in lines[curve.lines] { path.addLines(between: points[line.points].map { CGPoint($0) }) }
        return path
    }
}
/// The straight pieces of an edge figure, in short paths of one color each. The figure only turns while it moves, so they are built once.
final class EdgePaths {
    private(set) var parts: [(path: CGPath, side: Int, part: Int)] = []
    /// Long paths that cross themselves are slow to outline.
    private static let longest = 60

    func build(_ edges: ThalloEngine.Scene.Edges) {
        guard parts.isEmpty else { return }
        for (_, all) in Dictionary(grouping: edges.segments, by: { $0.side * 100 + $0.part }).sorted(by: { $0.key < $1.key }) {
            for start in stride(from: 0, to: all.count, by: Self.longest) {
                let path = CGMutablePath()
                for s in all[start ..< min(all.count, start + Self.longest)] {
                    if path.isEmpty || path.currentPoint != CGPoint(s.from) { path.move(to: CGPoint(s.from)) }
                    path.addLine(to: CGPoint(s.to))
                }
                parts.append((path, all[0].side, all[0].part))
            }
        }
    }
}

/// SwiftUI Canvas.
struct CanvasStage: View {
    let test: SpeedTest, job: Job
    private let shapes: Shapes, edgePaths = EdgePaths()
    init(test: SpeedTest, job: Job) { (self.test, self.job, shapes) = (test, job, Shapes(job.sketch)) }

    var body: some View {
        TimelineView(.animation(paused: job.isStill)) { time in
            Canvas(opaque: true) { g, size in
                _ = time.date // a new moment draws a new picture
                let scene = test.picture(job, bendsLines: true)
                g.fill(Path(CGRect(origin: .zero, size: size)), with: .color(scene.palette[0].color))
                g.translateBy(x: size.width / 2, y: size.height / 2)
                if let gradient = scene.gradient {
                    g.drawLayer { layer in
                        draw(scene, &layer)
                        layer.blendMode = .sourceIn
                        layer.fill(Path(CGRect(x: -size.width, y: -size.height, width: size.width * 2, height: size.height * 2)),
                                   with: .radialGradient(Gradient(colors: gradient.colors.map(\.color)), center: .zero, startRadius: 0, endRadius: gradient.reach))
                    }
                } else { draw(scene, &g) }
            }
        }
    }

    private func draw(_ scene: ThalloEngine.Scene, _ g: inout GraphicsContext) {
        let ground = scene.palette[0].color
        func pen(_ width: Double) -> StrokeStyle { StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }
        switch scene.content {
        case .copies(let copies):
            let all = Path(shapes.all), body = Path(shapes.body)
            for copy in copies {
                var c = g
                c.concatenate(copy.transform); c.opacity = copy.alpha
                guard scene.isFilled else { c.stroke(all, with: .color(copy.color.color), style: pen(copy.lineWidth)); continue }
                c.fill(body, with: .color(copy.color.color))
                if scene.gradient != nil { c.blendMode = .destinationOut }
                c.stroke(all, with: .color(ground), style: pen(copy.lineWidth))
            }
        case .curves(let curves):
            for curve in curves.curves {
                let path = Path(curves.path(curve)), color = curve.color.color.opacity(curve.alpha)
                if scene.isFilled { g.fill(path, with: .color(color)) }
                g.stroke(path, with: .color(scene.isFilled ? ground : color), style: pen(curve.lineWidth))
            }
        case .edges(let edges):
            var c = g
            c.translateBy(x: edges.center.x, y: edges.center.y); c.rotate(by: .radians(edges.turn)); c.translateBy(x: -edges.center.x, y: -edges.center.y)
            edgePaths.build(edges)
            for p in edgePaths.parts { c.stroke(Path(p.path), with: .color(edges.colors[p.side][p.part].color), style: pen(edges.lineWidth)) }
        }
    }
}

/// Core Graphics into a picture of our own, which the screen then shows.
struct BitmapStage: View {
    let test: SpeedTest, job: Job
    private let shapes: Shapes, edgePaths = EdgePaths()
    @Environment(\.displayScale) private var pixels
    init(test: SpeedTest, job: Job) { (self.test, self.job, shapes) = (test, job, Shapes(job.sketch)) }

    var body: some View {
        TimelineView(.animation(paused: job.isStill)) { time in
            GeometryReader { screen in
                if let picture = draw(at: time.date, screen.size) { Image(decorative: picture, scale: pixels) }
            }
        }
    }

    private func draw(at _: Date, _ size: CGSize) -> CGImage? {
        test.size = size
        let wide = Int(size.width * pixels), tall = Int(size.height * pixels)
        guard wide > 0, let g = CGContext(data: nil, width: wide, height: tall, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        let scene = test.picture(job, bendsLines: true), ground = scene.palette[0].cgColor()
        g.setFillColor(ground); g.fill(CGRect(x: 0, y: 0, width: wide, height: tall))
        g.translateBy(x: Double(wide) / 2, y: Double(tall) / 2); g.scaleBy(x: pixels, y: -pixels)
        g.setLineCap(.round); g.setLineJoin(.round)
        if scene.gradient != nil { g.beginTransparencyLayer(auxiliaryInfo: nil) }
        switch scene.content {
        case .copies(let copies):
            for copy in copies {
                g.saveGState()
                g.concatenate(copy.transform); g.setLineWidth(copy.lineWidth)
                if scene.isFilled {
                    g.setFillColor(copy.color.cgColor(copy.alpha)); g.addPath(shapes.body); g.fillPath()
                    if scene.gradient != nil { g.setBlendMode(.destinationOut) }
                    g.setStrokeColor(ground)
                } else { g.setStrokeColor(copy.color.cgColor(copy.alpha)) }
                g.addPath(shapes.all); g.strokePath()
                g.restoreGState()
            }
        case .curves(let curves):
            for curve in curves.curves {
                let path = curves.path(curve), color = curve.color.cgColor(curve.alpha)
                if scene.isFilled { g.setFillColor(color); g.addPath(path); g.fillPath() }
                g.setLineWidth(curve.lineWidth); g.setStrokeColor(scene.isFilled ? ground : color); g.addPath(path); g.strokePath()
            }
        case .edges(let edges):
            g.translateBy(x: edges.center.x, y: edges.center.y); g.rotate(by: edges.turn); g.translateBy(x: -edges.center.x, y: -edges.center.y)
            g.setLineWidth(edges.lineWidth)
            edgePaths.build(edges)
            for p in edgePaths.parts { g.setStrokeColor(edges.colors[p.side][p.part].cgColor()); g.addPath(p.path); g.strokePath() }
        }
        if let gradient = scene.gradient, let colors = CGGradient(colorsSpace: nil, colors: gradient.colors.map { $0.cgColor() } as CFArray, locations: nil) {
            g.setBlendMode(.sourceIn)
            g.drawRadialGradient(colors, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: gradient.reach, options: .drawsAfterEndLocation)
            g.endTransparencyLayer()
        }
        return g.makeImage()
    }
}
