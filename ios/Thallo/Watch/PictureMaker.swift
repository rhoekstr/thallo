import CoreGraphics
import ThalloEngine

/// Makes small still pictures, for the history and the view of every style, away from the screen's thread.
actor PictureMaker {
    private struct Key: Hashable { let sketch: ObjectIdentifier, look: Look, width, height: Int }
    private let engine: Engine
    private var known: [Key: CGImage] = [:]
    /// Keeps the pictures' drawing alive, so its identity stays its own.
    private var sketch: Sketch?

    init(design: Design, detail: Double) { engine = Engine(design: design, detail: detail) }

    /// The finished piece as it looks on a screen of one size, drawn smaller, with heavier lines.
    func picture(_ sketch: Sketch, _ look: Look, screen: CGSize, pixels: Double, bolder: Double) -> CGImage? {
        guard screen.width > 0, screen.height > 0 else { return nil }
        if self.sketch !== sketch { (self.sketch, known) = (sketch, [:]) }
        let zoom = pixels / screen.width, key = Key(sketch: ObjectIdentifier(sketch), look: look, width: Int(pixels.rounded()), height: Int((screen.height * zoom).rounded()))
        if let made = known[key] { return made }
        guard key.width > 0, key.height > 0, !Task.isCancelled, let space = CGColorSpace(name: CGColorSpace.sRGB),
              let g = CGContext(data: nil, width: key.width, height: key.height, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        let scene = engine.finished(sketch, look, bolder: bolder, width: screen.width, height: screen.height)
        g.translateBy(x: Double(key.width) / 2, y: Double(key.height) / 2); g.scaleBy(x: zoom, y: -zoom)
        paint(scene, sketch, g)
        let made = g.makeImage()
        if known.count > 120 { known = [:] }
        known[key] = made
        return made
    }

    private func paint(_ scene: Scene, _ sketch: Sketch, _ g: CGContext) {
        func color(_ c: RGB, _ alpha: Double = 1) -> CGColor { CGColor(srgbRed: c.red, green: c.green, blue: c.blue, alpha: alpha) }
        let ground = color(scene.palette[0]), everything = CGRect(x: -2000, y: -2000, width: 4000, height: 4000)
        g.setFillColor(ground); g.fill(everything)
        g.setLineCap(.round); g.setLineJoin(.round)
        if scene.gradient != nil { g.beginTransparencyLayer(auxiliaryInfo: nil) }
        g.saveGState()
        switch scene.content {
        case .copies(let copies):
            let all = CGPath.outlines(sketch.outlines), body = CGPath.outlines(sketch.body)
            for copy in copies {
                g.saveGState()
                g.translateBy(x: copy.x, y: copy.y); g.rotate(by: copy.rotation); g.scaleBy(x: copy.scale * copy.flip, y: copy.scale)
                fillAndStroke(scene, all, body: body, color(copy.color, copy.alpha), ground, width: copy.lineWidth, g)
                g.restoreGState()
            }
        case .curves(let curves):
            for curve in curves.curves {
                let all = CGMutablePath(), body = CGMutablePath()
                for line in curves.lines[curve.lines] {
                    let points = curves.points[line.points].map { CGPoint($0) }
                    all.addLines(between: points)
                    if line.isClosed { body.addLines(between: points) }
                }
                fillAndStroke(scene, all, body: body, color(curve.color, curve.alpha), ground, width: curve.lineWidth, g)
            }
        case .edges(let edges):
            if scene.isFilled { g.setFillColor(scene.gradient == nil ? color(scene.palette[3]) : color(.white, 0.3)); g.addPath(EdgePath.loop(edges.segments)); g.fillPath() }
            g.setLineWidth(edges.lineWidth)
            for group in EdgePath.grouped(edges.segments, longest: 60) { g.setStrokeColor(color(edges.colors[group.side][group.part])); g.addPath(group.path); g.strokePath() }
        }
        g.restoreGState()
        guard let gradient = scene.gradient else { return }
        if let colors = CGGradient(colorsSpace: nil, colors: gradient.colors.map { color($0) } as CFArray, locations: nil) {
            g.setBlendMode(.sourceIn)
            g.drawRadialGradient(colors, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: gradient.reach, options: .drawsAfterEndLocation)
        }
        g.endTransparencyLayer()
    }

    /// Bodies are filled, then outlined in the ground color. When color follows distance, the outline cuts through to the ground instead.
    private func fillAndStroke(_ scene: Scene, _ all: CGPath, body: CGPath, _ ink: CGColor, _ ground: CGColor, width: Double, _ g: CGContext) {
        g.saveGState()
        if scene.isFilled {
            g.setFillColor(ink); g.addPath(body); g.fillPath()
            if scene.gradient != nil { g.setBlendMode(.destinationOut) }
        }
        g.setLineWidth(width); g.setStrokeColor(scene.isFilled ? ground : ink); g.addPath(all); g.strokePath()
        g.restoreGState()
    }
}
