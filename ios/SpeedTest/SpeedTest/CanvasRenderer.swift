import SwiftUI

/// SwiftUI Canvas: drawing calls much like Core Graphics, carried out by the graphics chip.
final class CanvasRenderer: UIView, Renderer {
    static let title = "SwiftUI Canvas"
    let chipTimes: [Double] = []
    private let model = CanvasModel()
    private let host: UIHostingController<CanvasScreen>

    override init(frame: CGRect) {
        host = UIHostingController(rootView: CanvasScreen(model: model))
        super.init(frame: frame)
        host.safeAreaRegions = []
        host.view.frame = bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(host.view)
    }
    required init?(coder: NSCoder) { fatalError("Not used from a storyboard") }

    func load(_ scene: TestScene, from file: SceneFile) {
        model.all = Path(CGPath.make(scene.all)); model.body = Path(CGPath.make(scene.body)); model.veins = Path(CGPath.make(scene.veins))
        (model.scene, model.file) = (scene, file)
    }
    func show(_ frame: Int) { model.frame = frame }
}

@Observable final class CanvasModel {
    var frame = 0
    @ObservationIgnored var scene: TestScene?
    @ObservationIgnored var file: SceneFile?
    @ObservationIgnored var all = Path()
    @ObservationIgnored var body = Path()
    @ObservationIgnored var veins = Path()
}

struct CanvasScreen: View {
    let model: CanvasModel
    var body: some View {
        let frame = model.frame // read here, so a new frame redraws the canvas
        Canvas(opaque: true) { g, size in
            guard let scene = model.scene, let file = model.file else { return }
            g.fill(Path(CGRect(origin: .zero, size: size)), with: color(scene.ground))
            g.translateBy(x: size.width / 2, y: size.height / 2)
            let zoom = file.cover(size); g.scaleBy(x: zoom, y: zoom)
            if scene.far { g.drawLayer { draw(scene, scene.frames[frame], file, &$0) } } else { draw(scene, scene.frames[frame], file, &g) }
        }
        .ignoresSafeArea()
    }

    private func color(_ packed: UInt32) -> GraphicsContext.Shading {
        let c = parts(packed)
        return .color(.sRGB, red: c.red, green: c.green, blue: c.blue, opacity: c.alpha)
    }

    private func draw(_ scene: TestScene, _ frame: Frame, _ file: SceneFile, _ g: inout GraphicsContext) {
        func pen(_ width: CGFloat) -> StrokeStyle { StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }
        if scene.isCopies {
            file.records(frame, as: Copy.self) { copies in
                for copy in copies {
                    var c = g; c.concatenate(copy.transform)
                    let pen = pen(CGFloat(copy.lineWidth))
                    guard scene.fill else { c.stroke(model.all, with: color(copy.color), style: pen); continue }
                    c.fill(model.body, with: color(copy.color))
                    if scene.far { c.blendMode = .destinationOut }
                    c.stroke(model.body, with: color(scene.ground), style: pen)
                    if !model.veins.isEmpty { c.stroke(model.veins, with: color(scene.ground), style: pen) }
                }
            }
        } else {
            var c = g
            if let spin = frame.spin?.map({ CGFloat($0) }) { c.translateBy(x: spin[0], y: spin[1]); c.rotate(by: .radians(spin[2])); c.translateBy(x: -spin[0], y: -spin[1]) }
            file.records(frame, as: Point.self) { points in runs(points) { path, width, packed in c.stroke(Path(path), with: color(packed), style: pen(width)) } }
        }
        if scene.far, let stops = frame.gradient {
            let colors = stops.map { packed in let c = parts(packed); return Color(.sRGB, red: c.red, green: c.green, blue: c.blue) }
            g.blendMode = .sourceIn
            g.fill(Path(CGRect(x: -2000, y: -2000, width: 4000, height: 4000)), with: .radialGradient(Gradient(colors: colors), center: .zero, startRadius: 0, endRadius: scene.reach))
        }
    }
}
