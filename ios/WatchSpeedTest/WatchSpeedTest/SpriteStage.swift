import SpriteKit
import SwiftUI
import ThalloEngine

/// SpriteKit. Every copy is one sprite, and all of them share one small texture that holds, for each spot, how far away the drawing's
/// nearest line is. A shader turns that into a line of any weight, so copies stay sharp at any size and the graphics chip does the drawing.
struct SpriteStage: View {
    @State private var scene: ArtScene
    init(test: SpeedTest, job: Job, size: CGSize) { _scene = State(initialValue: ArtScene(test: test, job: job, size: size)) }
    var body: some View { SpriteView(scene: scene, preferredFramesPerSecond: 60) }
}

/// The drawing measured on a grid. Red is the distance to the nearest line, green is the distance to the edge of the filled part, over half inside it.
struct DistanceField {
    static let cells = 256, range = 0.25
    let texture: SKTexture
    /// The square it covers, in the drawing's units.
    let corner: ThalloEngine.Point, side: Double

    init(_ sketch: Sketch) {
        let n = Self.cells, all = sketch.fineLines, hasClosed = sketch.outlines.contains(where: \.isClosed)
        let points = all.flatMap(\.points), low = points.reduce(points[0]) { pointwiseMin($0, $1) }, high = points.reduce(points[0]) { pointwiseMax($0, $1) }
        let side = max(high.x - low.x, high.y - low.y) + 2 * Self.range, corner = (low + high) / 2 - side / 2, step = side / Double(n)
        struct Piece { let from, along: SIMD2<Float>, over: Float, isBody: Bool }
        let pieces = zip(sketch.outlines, all).flatMap { outline, line in
            let p = simplify(line.points[...], step / 6)
            let isBody = outline.isClosed || !hasClosed
            return zip(p, p.dropFirst() + (isBody ? [p[0]] : [])).map { a, b in
                let d = SIMD2<Float>(b - a)
                return Piece(from: SIMD2<Float>(a), along: d, over: 1 / max((d * d).sum(), 1e-12), isBody: isBody)
            }
        }
        // An open line that fills is closed by a straight edge, which is filled up to but not drawn.
        let open = Set(zip(sketch.outlines, all).flatMap { outline, line in outline.isClosed ? [] : [SIMD2<Float>(line.points[line.points.count - 1])] })
        let isDrawn = pieces.map { !open.contains($0.from) }
        var bytes = [UInt8](repeating: 255, count: n * n * 4)
        for row in 0 ..< n {
            for column in 0 ..< n {
                let q = SIMD2<Float>(corner + ThalloEngine.Point(Double(column) + 0.5, Double(row) + 0.5) * step)
                var line = Float.infinity, edge = Float.infinity, winding = 0
                for (piece, isDrawn) in zip(pieces, isDrawn) {
                    let v = q - piece.from, t = min(1, max(0, (v * piece.along).sum() * piece.over)), away = v - piece.along * t, d = (away * away).sum()
                    if isDrawn, d < line { line = d }
                    guard piece.isBody else { continue }
                    if d < edge { edge = d }
                    let below = piece.from.y <= q.y, crosses = below != (piece.from.y + piece.along.y <= q.y)
                    if crosses, piece.from.x + piece.along.x * (q.y - piece.from.y) / piece.along.y > q.x { winding += below ? 1 : -1 }
                }
                let i = (row * n + column) * 4, inside: Float = winding != 0 ? 1 : -1, range = Float(Self.range)
                bytes[i] = UInt8(min(1, line.squareRoot() / range) * 255)
                bytes[i + 1] = UInt8(min(1, max(0, 0.5 + inside * edge.squareRoot() / range / 2)) * 255)
            }
        }
        texture = SKTexture(data: Data(bytes), size: CGSize(width: n, height: n))
        texture.filteringMode = .linear
        (self.corner, self.side) = (corner, side)
    }
}

final class ArtScene: SKScene {
    private let test: SpeedTest, job: Job, field: DistanceField, art = SKNode(), edgePaths = EdgePaths()
    private var sprites: [SKSpriteNode] = [], shapes: [SKShapeNode] = [], widths: [Int: SKAttributeValue] = [:]
    private let gradient = SKUniform(name: "u_gradient", texture: SKTexture(data: Data([255, 255, 255, 255]), size: CGSize(width: 1, height: 1))), ground = SKUniform(name: "u_ground", vectorFloat3: .zero)
    private let ink: SKShader, pixels = WKInterfaceDevice.current().screenScale
    /// Copies larger than this, in points, are bent in the curved styles. Smaller ones look the same turned and scaled.
    private let bendsFrom = 7.0, cuts = 6

    init(test: SpeedTest, job: Job, size: CGSize) {
        let start = ProcessInfo.processInfo.systemUptime
        (self.test, self.job, field) = (test, job, DistanceField(job.sketch))
        test.measured(ProcessInfo.processInfo.systemUptime - start)
        let source = """
        void main() {
            vec4 field = texture2D(u_texture, v_tex_coord);
            vec2 right = dfdx(v_tex_coord), down = dfdy(v_tex_coord);
            float unit = max(sqrt(abs(right.x * down.y - right.y * down.x)) * u_side, 0.000001);
            float line = clamp(0.5 + a_width * 0.5 - field.r * u_range / unit, 0.0, 1.0);
            vec3 ink = v_color_mix.rgb / max(v_color_mix.a, 0.001);
            if (u_far > 0.5) { ink = texture2D(u_gradient, vec2(length(gl_FragCoord.xy - u_middle) / u_reach, 0.5)).rgb; }
            float body = u_fill * clamp(0.5 + (field.g - 0.5) * 2.0 * u_range / unit, 0.0, 1.0);
            vec3 pen = mix(ink, u_ground, u_fill);
            float alpha = v_color_mix.a;
            gl_FragColor = vec4(pen * line + ink * body * (1.0 - line), line + body * (1.0 - line)) * alpha;
        }
        """
        ink = SKShader(source: source, uniforms: [
            SKUniform(name: "u_side", float: Float(field.side)), SKUniform(name: "u_range", float: Float(DistanceField.range)),
            SKUniform(name: "u_fill", float: job.look.pen == .fill ? 1 : 0), SKUniform(name: "u_far", float: job.look.colorBy == .distance ? 1 : 0),
            SKUniform(name: "u_middle", vectorFloat2: SIMD2(Float(size.width * pixels / 2), Float(size.height * pixels / 2))),
            SKUniform(name: "u_reach", float: Float(hypot(size.width, size.height) / 2 * pixels)), gradient, ground,
        ])
        ink.attributes = [SKAttribute(name: "a_width", type: .float)]
        super.init(size: size)
        test.size = size
        scaleMode = .fill
        anchorPoint = CGPoint(x: 0.5, y: 0.5)
        art.yScale = -1 // the engine's y runs down
        addChild(art)
        if job.isStill { show() }
    }
    required init?(coder: NSCoder) { fatalError("Not used from a file") }

    override func update(_ time: TimeInterval) { if !job.isStill { show() } }

    /// Few different values, kept, so frames make no new ones.
    private func width(_ points: Double) -> SKAttributeValue {
        let key = Int((points * pixels * 16).rounded())
        if let known = widths[key] { return known }
        let made = SKAttributeValue(float: Float(key) / 16)
        widths[key] = made
        return made
    }

    private func sprite(_ i: Int) -> SKSpriteNode {
        if i < sprites.count { sprites[i].isHidden = false; return sprites[i] }
        let made = SKSpriteNode(texture: field.texture, size: CGSize(width: field.side, height: field.side))
        made.anchorPoint = CGPoint(x: -field.corner.x / field.side, y: -field.corner.y / field.side)
        made.shader = ink; made.colorBlendFactor = 1; made.zPosition = CGFloat(i) / 1000
        sprites.append(made); art.addChild(made)
        return made
    }

    private func show() {
        let scene = test.picture(job, bendsLines: false)
        let c = scene.palette[0].parts
        backgroundColor = SKColor(red: c.red, green: c.green, blue: c.blue, alpha: 1)
        ground.vectorFloat3Value = SIMD3(Float(c.red), Float(c.green), Float(c.blue))
        if let colors = scene.gradient?.colors {
            gradient.textureValue = SKTexture(data: Data(colors.flatMap { [UInt8($0.value >> 16 & 255), UInt8($0.value >> 8 & 255), UInt8($0.value & 255), 255] }), size: CGSize(width: colors.count, height: 1))
        }
        var used = 0
        switch scene.content {
        case .copies(let copies):
            for copy in copies {
                let s = sprite(used); used += 1
                s.position = CGPoint(x: copy.x, y: copy.y); s.zRotation = copy.rotation; s.xScale = copy.scale * copy.flip; s.yScale = copy.scale
                paint(s, copy.color, copy.alpha, copy.lineWidth * copy.scale)
            }
        case .curves(let curves):
            let sketch = job.sketch, middle = sketch.middle, half = sketch.half
            for curve in curves.curves {
                let s = sprite(used); used += 1
                paint(s, curve.color, curve.alpha, curve.lineWidth)
                if curve.scale * half > bendsFrom {
                    let spots = (0 ... cuts).flatMap { y in (0 ... cuts).map { x in SIMD2(Double(x), Double(y)) / Double(cuts) } }
                    s.position = .zero; s.zRotation = 0; s.setScale(1)
                    s.warpGeometry = SKWarpGeometryGrid(columns: cuts, rows: cuts, sourcePositions: spots.map { SIMD2<Float>($0) },
                                                        destinationPositions: spots.map { SIMD2<Float>((curves.space.place(field.corner + $0 * field.side, curve.bend) - field.corner) / field.side) })
                } else {
                    if s.warpGeometry != nil { s.warpGeometry = nil }
                    let at = curves.space.place(middle, curve.bend), right = (curves.space.place(middle + [half / 2, 0], curve.bend) - curves.space.place(middle - [half / 2, 0], curve.bend)) / half
                    let origin = at - SIMD2(right.x * middle.x - right.y * middle.y, right.y * middle.x + right.x * middle.y)
                    s.position = CGPoint(origin); s.zRotation = atan2(right.y, right.x); s.setScale(hypot(right.x, right.y))
                }
            }
        case .edges(let edges):
            // The figure turns as a whole, so its outlines are built once and only their colors change.
            if shapes.isEmpty {
                edgePaths.build(edges)
                for p in edgePaths.parts {
                    let s = SKShapeNode(path: p.path)
                    s.lineCap = .round; s.lineJoin = .round; s.lineWidth = edges.lineWidth; s.zPosition = CGFloat(shapes.count) / 1000
                    shapes.append(s); art.addChild(s)
                }
            }
            let turn = edges.turn, c = edges.center
            for (s, part) in zip(shapes, edgePaths.parts) {
                s.zRotation = turn
                s.position = CGPoint(x: c.x - cos(turn) * c.x + sin(turn) * c.y, y: c.y - sin(turn) * c.x - cos(turn) * c.y)
                let p = edges.colors[part.side][part.part].parts; s.strokeColor = SKColor(red: p.red, green: p.green, blue: p.blue, alpha: 1)
            }
        }
        for s in sprites[used...] { s.isHidden = true }
    }

    private func paint(_ s: SKSpriteNode, _ color: RGB, _ alpha: Double, _ lineWidth: Double) {
        let c = color.parts
        s.color = SKColor(red: c.red, green: c.green, blue: c.blue, alpha: 1); s.alpha = alpha
        s.setValue(width(lineWidth), forAttribute: "a_width")
    }
}
