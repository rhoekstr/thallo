import UIKit

/// Something that can put one frame of a test scene on the screen.
@MainActor protocol Renderer: UIView {
    static var title: String { get }
    func load(_ scene: TestScene, from file: SceneFile)
    func show(_ frame: Int)
    /// Time the graphics chip spent on each frame, when it can be read.
    var chipTimes: [Double] { get }
}

/// Core Graphics: the processor draws every pixel.
final class CoreGraphicsRenderer: UIView, Renderer {
    static let title = "Core Graphics"
    let chipTimes: [Double] = []
    private var scene: TestScene?, file: SceneFile?, frameIndex = 0
    private var all = CGPath.make(""), body = CGPath.make(""), veins = CGPath.make("")
    private var colors: [UInt32: CGColor] = [:]

    override init(frame: CGRect) { super.init(frame: frame); isOpaque = true; clearsContextBeforeDrawing = false }
    required init?(coder: NSCoder) { fatalError("Not used from a storyboard") }

    func load(_ scene: TestScene, from file: SceneFile) {
        (self.scene, self.file) = (scene, file)
        all = .make(scene.all); body = .make(scene.body); veins = .make(scene.veins)
    }

    func show(_ frame: Int) { frameIndex = frame; setNeedsDisplay(); layer.displayIfNeeded() }

    private func color(_ packed: UInt32) -> CGColor {
        if let known = colors[packed] { return known }
        let c = parts(packed), made = CGColor(srgbRed: c.red, green: c.green, blue: c.blue, alpha: c.alpha)
        colors[packed] = made
        return made
    }

    override func draw(_ rect: CGRect) {
        guard let scene, let file, let g = UIGraphicsGetCurrentContext() else { return }
        let frame = scene.frames[frameIndex], zoom = file.cover(bounds.size)
        g.setFillColor(color(scene.ground)); g.fill(bounds)
        g.translateBy(x: bounds.midX, y: bounds.midY); g.scaleBy(x: zoom, y: zoom)
        g.setLineCap(.round); g.setLineJoin(.round)
        if scene.far { g.beginTransparencyLayer(auxiliaryInfo: nil) }
        if scene.isCopies {
            file.records(frame, as: Copy.self) { copies in for copy in copies { draw(copy, in: scene, g) } }
        } else {
            if let spin = frame.spin?.map({ CGFloat($0) }) { g.translateBy(x: spin[0], y: spin[1]); g.rotate(by: spin[2]); g.translateBy(x: -spin[0], y: -spin[1]) }
            file.records(frame, as: Point.self) { points in
                runs(points) { path, width, packed in g.setLineWidth(width); g.setStrokeColor(color(packed)); g.addPath(path); g.strokePath() }
            }
        }
        if scene.far, let stops = frame.gradient, let gradient = CGGradient(colorsSpace: nil, colors: stops.map(color) as CFArray, locations: nil) {
            g.setBlendMode(.sourceIn)
            g.drawRadialGradient(gradient, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: scene.reach, options: .drawsAfterEndLocation)
            g.endTransparencyLayer()
        }
    }

    private func draw(_ copy: Copy, in scene: TestScene, _ g: CGContext) {
        g.saveGState(); defer { g.restoreGState() }
        g.concatenate(copy.transform); g.setLineWidth(CGFloat(copy.lineWidth))
        guard scene.fill else { g.setStrokeColor(color(copy.color)); g.addPath(all); g.strokePath(); return }
        g.setFillColor(color(copy.color)); g.addPath(body); g.fillPath()
        if scene.far { g.setBlendMode(.destinationOut) } else { g.setStrokeColor(color(scene.ground)) }
        g.addPath(body); g.addPath(veins); g.strokePath()
    }
}
