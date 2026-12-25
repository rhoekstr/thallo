import SpriteKit
import ThalloEngine
import WatchKit

/// Asks for each frame just before SpriteKit draws it.
nonisolated final class ArtScene: SKScene {
    /// Set once, before the scene is shown.
    nonisolated(unsafe) var draw: @MainActor () -> Void = {}
    override func update(_ time: TimeInterval) {
        let draw = draw
        // SpriteKit does not promise which thread this is on a watch
        if Thread.isMainThread { MainActor.assumeIsolated { draw() } } else { DispatchQueue.main.sync { draw() } }
    }
}

/// Draws the art with SpriteKit, since a watch has no Metal of its own. Every copy is a sprite of the drawing's distance field.
/// The drawing under the finger, and edge of edges, are plain shapes.
final class ArtPainter {
    let scene = ArtScene(size: CGSize(width: 1, height: 1))
    private let studio: Studio, art = SKNode()
    private var field: (sketch: Sketch, field: DistanceField)?
    private var sprites: [SKSpriteNode] = [], used = 0
    private let pixels = WKInterfaceDevice.current().screenScale
    private var widths: [Int: SKAttributeValue] = [:], colors: [UInt32: SKColor] = [:]

    /// The drawing before it grows: what fills, and its lines.
    private let body = SKShapeNode(), outline = SKShapeNode()
    /// Edge of edges: what fills, and its lines in short pieces of one color each, since long paths that cross themselves are slow.
    private let figure = SKNode(), inside = SKShapeNode()
    private var pieces: [(node: SKShapeNode, side: Int, part: Int)] = []
    private struct Figure: Equatable { let sketch: ObjectIdentifier, copies: Int, size, width, height, level: Double }
    /// The finished figure on screen, which only turns.
    private var settled: Figure?

    private let side = SKUniform(name: "u_side", float: 1), fill = SKUniform(name: "u_fill", float: 0), far = SKUniform(name: "u_far", float: 0)
    private let middle = SKUniform(name: "u_middle", vectorFloat2: .zero), reach = SKUniform(name: "u_reach", float: 1), ground = SKUniform(name: "u_ground", vectorFloat3: .zero)
    private let gradient = SKUniform(name: "u_gradient", texture: SKTexture(data: Data([255, 255, 255, 255]), size: CGSize(width: 1, height: 1)))
    /// For copies, and for shapes when color follows distance.
    private let ink, glow: SKShader

    /// Copies larger than this, in points, bend in the curved styles. Smaller ones look the same turned and scaled.
    private static let bendsFrom = 7.0, cuts = 6, longest = 60

    init(studio: Studio) {
        self.studio = studio
        ink = SKShader(source: """
        void main() {
            vec4 field = texture2D(u_texture, v_tex_coord);
            vec2 right = dfdx(v_tex_coord), down = dfdy(v_tex_coord);
            float pixel = max(sqrt(abs(right.x * down.y - right.y * down.x)) * u_side, 0.000001);
            float line = field.r > 0.995 ? 0.0 : clamp(0.5 + a_width * 0.5 - field.r * \(DistanceField.range) / pixel, 0.0, 1.0);
            vec3 ink = v_color_mix.rgb / max(v_color_mix.a, 0.001);
            if (u_far > 0.5) { ink = texture2D(u_gradient, vec2(length(gl_FragCoord.xy - u_middle) / u_reach, 0.5)).rgb; }
            float body = u_fill * clamp(0.5 + (field.g - 0.5) * 2.0 * \(DistanceField.range) / pixel, 0.0, 1.0);
            gl_FragColor = vec4(mix(ink, u_ground, u_fill) * line + ink * body * (1.0 - line), line + body * (1.0 - line)) * v_color_mix.a;
        }
        """, uniforms: [side, fill, far, middle, reach, gradient, ground])
        ink.attributes = [SKAttribute(name: "a_width", type: .float)]
        glow = SKShader(source: "void main() { gl_FragColor = vec4(texture2D(u_gradient, vec2(length(gl_FragCoord.xy - u_middle) / u_reach, 0.5)).rgb, 1.0) * v_color_mix.a; }", uniforms: [middle, reach, gradient])
        scene.scaleMode = .resizeFill
        scene.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        scene.addChild(art)
        figure.addChild(inside)
        for node in [figure, body, outline] { node.isHidden = true; art.addChild(node) }
        outline.zPosition = 1
        for shape in [body, inside] { shape.lineWidth = 0; shape.strokeColor = .clear }
        round(outline)
        scene.draw = { [weak self] in self?.draw() }
    }

    private func round(_ shape: SKShapeNode) { shape.lineCap = .round; shape.lineJoin = .round; shape.fillColor = .clear }

    private func draw() {
        let paper = studio.design.palette(studio.look)[0]
        scene.backgroundColor = color(paper)
        used = 0
        body.isHidden = true; outline.isHidden = true; figure.isHidden = true
        defer { for s in sprites[used...] where !s.isHidden { s.isHidden = true } }
        guard let frame = studio.frame() else { return }

        let zoom = studio.zoom
        art.xScale = zoom; art.yScale = -zoom // the engine's y runs down
        art.position = CGPoint(x: 0, y: -frame.shift)
        let scene = frame.scene, isFar = scene.gradient != nil, size = studio.size
        ground.vectorFloat3Value = SIMD3(Float(paper.red), Float(paper.green), Float(paper.blue))
        fill.floatValue = scene.isFilled ? 1 : 0; far.floatValue = isFar ? 1 : 0
        if let made = scene.gradient {
            gradient.textureValue = SKTexture(data: Data(made.colors.flatMap { [UInt8($0.value >> 16 & 255), UInt8($0.value >> 8 & 255), UInt8($0.value & 255), 255] }), size: CGSize(width: made.colors.count, height: 1))
            middle.vectorFloat2Value = SIMD2(Float(size.width * pixels / 2), Float((size.height / 2 + frame.shift) * pixels))
            reach.floatValue = Float(made.reach * pixels * studio.zoom)
        }
        if frame.isOnlySketch { showSketch(frame) } else {
            switch scene.content {
            case .copies(let copies): show(copies, frame)
            case .curves(let curves): show(curves, frame)
            case .edges(let edges): show(edges, frame)
            }
        }
    }

    // MARK: Sprites

    private func show(_ copies: [ThalloEngine.Scene.Copy], _ frame: Studio.Frame) {
        let field = field(frame.sketch), w = studio.size.width / 2 / studio.zoom, h = studio.size.height / 2 / studio.zoom
        for copy in copies {
            let reach = frame.sketch.radius * copy.scale
            if abs(copy.x) > w + reach || abs(copy.y) > h + reach { continue } // out of sight up close
            let s = sprite(field)
            if s.warpGeometry != nil { s.warpGeometry = nil }
            s.position = CGPoint(x: copy.x, y: copy.y); s.zRotation = copy.rotation; s.xScale = copy.scale * copy.flip; s.yScale = copy.scale
            paint(s, copy.color, copy.alpha, copy.lineWidth * copy.scale)
        }
    }

    private func show(_ curves: ThalloEngine.Scene.Curves, _ frame: Studio.Frame) {
        let field = field(frame.sketch), space = curves.space, middle = frame.sketch.middle, half = frame.sketch.half, cuts = Self.cuts, zoom = studio.zoom, seen = hypot(studio.size.width, studio.size.height) / 2 / zoom
        let spots = (0 ... cuts).flatMap { y in (0 ... cuts).map { Point(Double($0), Double(y)) / Double(cuts) } }, from = spots.map { SIMD2<Float>($0) }
        for curve in curves.curves {
            if zoom > 1 {
                let at = space.place(middle, curve.bend)
                if hypot(at.x, at.y) > seen + curve.scale * half * 2.2 { continue } // out of sight up close
            }
            let s = sprite(field)
            paint(s, curve.color, curve.alpha, curve.lineWidth)
            if curve.scale * half * zoom > Self.bendsFrom {
                s.position = .zero; s.zRotation = 0; s.setScale(1)
                s.warpGeometry = SKWarpGeometryGrid(columns: cuts, rows: cuts, sourcePositions: from, destinationPositions: spots.map { SIMD2<Float>((space.place(field.corner + $0 * field.side, curve.bend) - field.corner) / field.side) })
            } else {
                if s.warpGeometry != nil { s.warpGeometry = nil }
                let at = space.place(middle, curve.bend), right = (space.place(middle + [half / 2, 0], curve.bend) - space.place(middle - [half / 2, 0], curve.bend)) / half
                s.position = CGPoint(at - [right.x * middle.x - right.y * middle.y, right.y * middle.x + right.x * middle.y])
                s.zRotation = atan2(right.y, right.x); s.setScale(hypot(right.x, right.y))
            }
        }
    }

    /// Measures each new drawing once.
    private func field(_ sketch: Sketch) -> DistanceField {
        if let field, field.sketch === sketch { return field.field }
        let made = DistanceField(sketch)
        field = (sketch, made)
        side.floatValue = Float(made.side)
        for s in sprites { fit(s, made) }
        return made
    }
    private func fit(_ s: SKSpriteNode, _ field: DistanceField) {
        s.warpGeometry = nil
        s.xScale = 1; s.yScale = 1
        s.texture = field.texture
        s.size = CGSize(width: field.side, height: field.side)
        s.anchorPoint = CGPoint(x: -field.corner.x / field.side, y: -field.corner.y / field.side)
    }
    private func sprite(_ field: DistanceField) -> SKSpriteNode {
        defer { used += 1 }
        if used < sprites.count { if sprites[used].isHidden { sprites[used].isHidden = false }; return sprites[used] }
        let made = SKSpriteNode(texture: field.texture)
        fit(made, field)
        made.shader = ink; made.colorBlendFactor = 1; made.zPosition = CGFloat(used) / 1000
        sprites.append(made); art.addChild(made)
        return made
    }
    private func paint(_ s: SKSpriteNode, _ c: RGB, _ alpha: Double, _ lineWidth: Double) {
        s.color = color(c); s.alpha = alpha
        s.setValue(width(lineWidth), forAttribute: "a_width")
    }

    /// Few different values, kept, so frames make no new ones.
    private func width(_ points: Double) -> SKAttributeValue {
        let key = Int((points * pixels * studio.zoom * 16).rounded())
        if let known = widths[key] { return known }
        let made = SKAttributeValue(float: Float(key) / 16)
        widths[key] = made
        return made
    }
    private func color(_ c: RGB) -> SKColor {
        if let known = colors[c.value] { return known }
        if colors.count > 4000 { colors = [:] }
        let made = SKColor(red: c.red, green: c.green, blue: c.blue, alpha: 1)
        colors[c.value] = made
        return made
    }

    // MARK: Shapes

    private func showSketch(_ frame: Studio.Frame) {
        let scene = frame.scene
        let (ink, weight): (RGB, Double) = switch scene.content {
        case .copies(let copies): copies.first.map { ($0.color, $0.lineWidth * $0.scale) } ?? (.white, 1)
        case .curves(let curves): curves.curves.first.map { ($0.color, $0.lineWidth) } ?? (.white, 1)
        case .edges(let edges): (edges.sketchColor, edges.lineWidth)
        }
        let glow = scene.gradient != nil ? glow : nil
        if scene.isFilled {
            body.path = .outlines(frame.sketch.body, scale: scene.unit)
            body.fillColor = color(ink); body.fillShader = glow; body.isHidden = false
        }
        outline.path = .outlines(frame.sketch.outlines, scale: scene.unit)
        outline.lineWidth = weight; outline.alpha = 1; outline.isHidden = false
        outline.strokeColor = color(scene.isFilled ? scene.palette[0] : ink); outline.strokeShader = scene.isFilled ? nil : glow
    }

    private func show(_ edges: ThalloEngine.Scene.Edges, _ frame: Studio.Frame) {
        let scene = frame.scene, look = studio.look, glow = scene.gradient != nil ? glow : nil
        let level = pow(2, log2(studio.zoom).rounded()) // SpriteKit blurs a line's edge as it scales it, so up close the figure is built larger
        let key = Figure(sketch: ObjectIdentifier(frame.sketch), copies: look.copies, size: look.size, width: studio.size.width, height: studio.size.height, level: level)
        if !frame.isGrown || settled != key {
            build(edges.segments, level)
            settled = frame.isGrown ? key : nil
        }
        figure.isHidden = false
        figure.setScale(1 / level)
        figure.alpha = 1 - edges.sketchAlpha
        figure.zRotation = edges.turn
        let c = edges.center, turn = edges.turn
        figure.position = CGPoint(x: c.x - cos(turn) * c.x + sin(turn) * c.y, y: c.y - sin(turn) * c.x - cos(turn) * c.y)
        for piece in pieces where !piece.node.isHidden {
            piece.node.strokeColor = color(edges.colors[piece.side][piece.part]); piece.node.strokeShader = glow
            piece.node.lineWidth = edges.lineWidth * level
        }
        inside.isHidden = !scene.isFilled
        if scene.isFilled { inside.fillColor = glow == nil ? color(scene.palette[3]) : SKColor(white: 1, alpha: 0.3); inside.fillShader = glow }
        guard edges.sketchAlpha > 0 else { return }
        outline.path = .outlines(frame.sketch.outlines, scale: scene.unit)
        outline.lineWidth = edges.lineWidth; outline.strokeColor = color(edges.sketchColor); outline.strokeShader = glow
        outline.alpha = edges.sketchAlpha; outline.isHidden = false
    }

    private func build(_ segments: [ThalloEngine.Scene.Edges.Segment], _ level: Double) {
        var larger = CGAffineTransform(scaleX: level, y: level)
        var count = 0
        for group in EdgePath.grouped(segments, longest: Self.longest) {
            if count == pieces.count { let node = SKShapeNode(); round(node); figure.addChild(node); pieces.append((node, 0, 0)) }
            let node = pieces[count].node
            node.path = group.path.copy(using: &larger); node.zPosition = 0.1 + CGFloat(count) / 100000; node.isHidden = false
            pieces[count] = (node, group.side, group.part)
            count += 1
        }
        for piece in pieces[count...] { piece.node.isHidden = true }
        inside.path = EdgePath.loop(segments).copy(using: &larger)
    }
}
