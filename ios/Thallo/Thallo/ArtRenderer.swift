import Metal
import ThalloEngine

/// A quiet line on top of the art that never gets saved: the ghost finger, the pause ring, the size and twist ring.
/// One point alone makes a dot.
struct Mark {
    var points: [Point]
    var width: Double
    var color: RGB
    var alpha: Double
}

/// Draws scenes with Metal. The drawing goes to the graphics chip once as triangles, then each frame sends only where the copies go.
final class ArtRenderer {
    /// One copy, or one loose piece of line. Matches Stamp in the Metal code.
    private struct Stamp {
        var a = SIMD2<Float>.zero, b = SIMD2<Float>.zero, c = SIMD2<Float>.zero
        /// In pixels of the scene, after the copy is in place.
        var width: Float
        /// -1 for a mirrored copy.
        var extra: Float = 1
        var color: UInt32
        var order: UInt32
    }
    private struct Screen { var toClip, center, middle: SIMD2<Float>; var turn, radius, unit, reach: Float; var ground, isTall, usesGradient: UInt32 }
    private enum Kind: Int32 { case copy, disk, whirl, piece }
    private struct Mesh { let corners, indices: any MTLBuffer; let count: Int }
    private struct MeshKey: Hashable { let isBent, isFilled: Bool; let level: Int }

    static let pixelFormat = MTLPixelFormat.bgra8Unorm, depthFormat = MTLPixelFormat.depth32Float_stencil8, samples = 4

    let device: any MTLDevice
    let queue: any MTLCommandQueue
    private let pipelines: [Kind: any MTLRenderPipelineState]
    private let fan, cover: any MTLRenderPipelineState
    private let paintsOnce, counts, covers: any MTLDepthStencilState
    private let capsules: [Mesh]
    private var meshes: [MeshKey: Mesh] = [:], meshSketch: Sketch?
    /// Three sets of memory, so the next frame can be written while the last is still being drawn.
    private var spare: [(any MTLBuffer)?] = [nil, nil, nil], turn = 0, used = 0
    private let free = DispatchSemaphore(value: 3)

    init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(), let library = try? device.makeLibrary(source: artShaders, options: nil) else { return nil }
        func pipeline(_ vertex: String, _ kind: Kind, writesColor: Bool = true) -> (any MTLRenderPipelineState)? {
            let d = MTLRenderPipelineDescriptor(), values = MTLFunctionConstantValues()
            var number = kind.rawValue
            values.setConstantValue(&number, type: .int, index: 0)
            d.vertexFunction = try? library.makeFunction(name: vertex, constantValues: values)
            d.fragmentFunction = library.makeFunction(name: "paint")
            d.rasterSampleCount = Self.samples; d.depthAttachmentPixelFormat = Self.depthFormat; d.stencilAttachmentPixelFormat = Self.depthFormat
            let c = d.colorAttachments[0]!
            c.pixelFormat = Self.pixelFormat; c.isBlendingEnabled = true; c.writeMask = writesColor ? .all : []
            c.sourceRGBBlendFactor = .sourceAlpha; c.destinationRGBBlendFactor = .oneMinusSourceAlpha
            c.sourceAlphaBlendFactor = .one; c.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            return try? device.makeRenderPipelineState(descriptor: d)
        }
        func test(_ compare: MTLCompareFunction, writes: Bool, stencil: (MTLCompareFunction, MTLStencilOperation)? = nil) -> (any MTLDepthStencilState)? {
            let d = MTLDepthStencilDescriptor(), s = MTLStencilDescriptor()
            d.depthCompareFunction = compare; d.isDepthWriteEnabled = writes
            if let stencil { s.stencilCompareFunction = stencil.0; s.depthStencilPassOperation = stencil.1; d.frontFaceStencil = s; d.backFaceStencil = s }
            return device.makeDepthStencilState(descriptor: d)
        }
        guard let copy = pipeline("stampCorner", .copy), let disk = pipeline("stampCorner", .disk), let whirl = pipeline("stampCorner", .whirl), let piece = pipeline("stampCorner", .piece),
              let fan = pipeline("fanCorner", .piece, writesColor: false), let cover = pipeline("coverCorner", .piece),
              let paintsOnce = test(.less, writes: true), let counts = test(.always, writes: false, stencil: (.always, .invert)), let covers = test(.less, writes: true, stencil: (.notEqual, .zero)) else { return nil }
        (self.device, self.queue, self.fan, self.cover, self.paintsOnce, self.counts, self.covers) = (device, queue, fan, cover, paintsOnce, counts, covers)
        pipelines = [.copy: copy, .disk: disk, .whirl: whirl, .piece: piece]
        capsules = [2, 5, 16].compactMap { Self.upload(ArtMesh(capsuleSteps: $0), device) }
    }

    private static func upload(_ mesh: ArtMesh, _ device: any MTLDevice) -> Mesh? {
        guard !mesh.indices.isEmpty,
              let corners = mesh.corners.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count) }),
              let indices = mesh.indices.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count) }) else { return nil }
        return Mesh(corners: corners, indices: indices, count: mesh.indices.count)
    }

    /// How far each level of detail may stray from the true curve, in the drawing's units.
    private static let tolerances = [0.0000125, 0.00005, 0.0004, 0.0016, 0.0064, 0.025]

    /// level is an index into tolerances, or for bent copies how many points to skip.
    private func mesh(_ sketch: Sketch, isBent: Bool, isFilled: Bool, level: Int) -> Mesh? {
        if meshSketch !== sketch { meshes = [:]; meshSketch = sketch }
        let key = MeshKey(isBent: isBent, isFilled: isFilled, level: level)
        if let known = meshes[key] { return known }
        let made = Self.upload(isBent ? ArtMesh(bending: sketch, isFilled: isFilled, skip: level) : ArtMesh(copiesOf: sketch, isFilled: isFilled, tolerance: Self.tolerances[level]), device)
        meshes[key] = made
        return made
    }

    /// Draws one frame and hands it to finish, which presents or reads it.
    /// - Parameters:
    ///   - size: the size the scene was made for.
    ///   - pixels: pixels for each unit of that size.
    func draw(_ scene: Scene?, _ sketch: Sketch?, ground: RGB, marks: [Mark] = [], size: SIMD2<Double>, pixels: Double, into pass: MTLRenderPassDescriptor, finish: (any MTLCommandBuffer) -> Void) {
        free.wait()
        guard let commands = queue.makeCommandBuffer() else { free.signal(); return }
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColor(red: ground.red, green: ground.green, blue: ground.blue, alpha: 1)
        pass.depthAttachment.loadAction = .clear; pass.depthAttachment.clearDepth = 1; pass.depthAttachment.storeAction = .dontCare
        pass.stencilAttachment.loadAction = .clear; pass.stencilAttachment.clearStencil = 0; pass.stencilAttachment.storeAction = .dontCare
        turn = (turn + 1) % spare.count; used = 0
        if let g = commands.makeRenderCommandEncoder(descriptor: pass) {
            var screen = Screen(toClip: SIMD2(Float(2 / size.x), Float(-2 / size.y)), center: .zero, middle: .zero, turn: 0, radius: 1, unit: Float(min(size.x, size.y) / 2), reach: Float(scene?.gradient?.reach ?? 1), ground: ground.packed(), isTall: 0, usesGradient: scene?.gradient == nil ? 0 : 1)
            var gradient = scene?.gradient?.colors.map { $0.packed() } ?? [0]
            g.setFragmentBytes(&gradient, length: gradient.count * 4, index: 2)
            g.setDepthStencilState(paintsOnce)
            if let scene, let sketch {
                switch scene.content {
                case .copies(let copies): draw(copies, scene, sketch, pixels, &screen, g)
                case .curves(let curves): draw(curves, scene, sketch, &screen, g)
                case .edges(let edges): draw(edges, scene, sketch, pixels, &screen, g)
                }
            }
            if !marks.isEmpty { draw(marks, pixels, &screen, g) }
            g.endEncoding()
        }
        commands.addCompletedHandler { [free] _ in free.signal() }
        finish(commands)
        commands.commit()
    }

    private func draw(_ copies: [Scene.Copy], _ scene: Scene, _ sketch: Sketch, _ pixels: Double, _ screen: inout Screen, _ g: any MTLRenderCommandEncoder) {
        guard let (stamps, offset) = room(copies.count, g) else { return }
        for (i, c) in copies.enumerated() {
            stamps[i] = Stamp(a: SIMD2(Float(c.x), Float(c.y)), b: SIMD2(Float(cos(c.rotation) * c.scale), Float(sin(c.rotation) * c.scale)), width: Float(c.lineWidth * c.scale), extra: Float(c.flip), color: c.color.packed(c.alpha), order: UInt32(i))
        }
        set(.copy, &screen, g)
        inRuns(copies.count, by: { let need = 0.3 / (copies[$0].scale * pixels); return Self.tolerances.lastIndex { $0 <= need } ?? 0 }) { run, level in
            stamp(mesh(sketch, isBent: false, isFilled: scene.isFilled, level: level), run, offset, g)
        }
    }

    private func draw(_ curves: Scene.Curves, _ scene: Scene, _ sketch: Sketch, _ screen: inout Screen, _ g: any MTLRenderCommandEncoder) {
        guard let (stamps, offset) = room(curves.curves.count, g) else { return }
        var kind = Kind.disk
        for (i, c) in curves.curves.enumerated() {
            var s = Stamp(width: Float(c.lineWidth), color: c.color.packed(c.alpha), order: UInt32(i))
            switch c.bend {
            case .disk(let a, let b, let turn): (s.a, s.b, s.c) = (SIMD2(a), SIMD2(b), SIMD2(turn))
            case .whirl(let along, let around, let size, let opening): kind = .whirl; (s.a, s.b) = (SIMD2(Float(along), Float(around)), SIMD2(Float(size), Float(opening)))
            }
            stamps[i] = s
        }
        screen.radius = Float(curves.space.radius); screen.isTall = curves.space.isTall ? 1 : 0; screen.middle = SIMD2(curves.space.middle)
        set(kind, &screen, g)
        inRuns(curves.curves.count, by: { curves.curves[$0].skip }) { run, skip in
            stamp(mesh(sketch, isBent: true, isFilled: scene.isFilled, level: skip), run, offset, g)
        }
    }

    private func draw(_ edges: Scene.Edges, _ scene: Scene, _ sketch: Sketch, _ pixels: Double, _ screen: inout Screen, _ g: any MTLRenderCommandEncoder) {
        if edges.sketchAlpha > 0, let (stamps, offset) = room(1, g) {
            stamps[0] = Stamp(b: SIMD2(Float(scene.unit), 0), width: Float(edges.lineWidth), color: edges.sketchColor.packed(edges.sketchAlpha), order: 0)
            set(.copy, &screen, g)
            stamp(mesh(sketch, isBent: false, isFilled: false, level: 2), 0 ..< 1, offset, g)
        }
        guard let (stamps, offset) = room(edges.segments.count, g) else { return }
        // pieces of one color are one line, so they share an order and paint each pixel once
        let parts = edges.colors(alpha: 1 - edges.sketchAlpha), k = parts.first?.count ?? 1
        let groups: (Scene.Edges.Segment) -> Int = switch scene.colorBy { case .copy: { $0.side }; case .round: { $0.part }; case .distance: { _ in 0 }; case .both: { $0.side * k + $0.part } }
        for (i, s) in edges.segments.enumerated() {
            stamps[i] = Stamp(a: SIMD2(s.from), b: SIMD2(s.to), width: Float(edges.lineWidth), color: parts[s.side][s.part], order: UInt32(groups(s) + 1))
        }
        screen.center = SIMD2(edges.center); screen.turn = Float(edges.turn)
        set(.piece, &screen, g)
        if scene.isFilled {
            g.setRenderPipelineState(fan); g.setDepthStencilState(counts)
            g.setVertexBufferOffset(offset, index: 0)
            g.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: edges.segments.count * 3)
            var color = scene.gradient != nil ? RGB.white.packed(0.3) : scene.palette[3].packed()
            g.setRenderPipelineState(cover); g.setDepthStencilState(covers)
            g.setVertexBytes(&color, length: 4, index: 0)
            g.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
            g.setVertexBuffer(spare[turn], offset: offset, index: 0); g.setDepthStencilState(paintsOnce)
            set(.piece, &screen, g)
        }
        stamp(capsule(edges.lineWidth * pixels), 0 ..< edges.segments.count, offset, g)
    }

    private func draw(_ marks: [Mark], _ pixels: Double, _ screen: inout Screen, _ g: any MTLRenderCommandEncoder) {
        guard let (stamps, offset) = room(marks.reduce(0) { $0 + max(1, $1.points.count - 1) }, g) else { return }
        screen.usesGradient = 0; screen.turn = 0
        set(.piece, &screen, g)
        var next = 0
        for (i, mark) in marks.enumerated() {
            let start = next, p = mark.points
            for j in 0 ..< max(1, p.count - 1) {
                stamps[next] = Stamp(a: SIMD2(p[j]), b: SIMD2(p[min(j + 1, p.count - 1)]), width: Float(mark.width), color: mark.color.packed(mark.alpha), order: UInt32(60000 + i))
                next += 1
            }
            stamp(capsule(mark.width * pixels), start ..< next, offset, g)
        }
    }

    private func capsule(_ width: Double) -> Mesh? { capsules[width < 5 ? 0 : width < 24 ? 1 : 2] }

    private func set(_ kind: Kind, _ screen: inout Screen, _ g: any MTLRenderCommandEncoder) {
        if let pipeline = pipelines[kind] { g.setRenderPipelineState(pipeline) }
        g.setVertexBytes(&screen, length: MemoryLayout<Screen>.stride, index: 1)
        g.setFragmentBytes(&screen, length: MemoryLayout<Screen>.stride, index: 1)
    }

    /// Memory for some stamps, good for this frame only.
    private func room(_ count: Int, _ g: any MTLRenderCommandEncoder) -> (UnsafeMutablePointer<Stamp>, offset: Int)? {
        guard count > 0 else { return nil }
        let bytes = count * MemoryLayout<Stamp>.stride
        if spare[turn] == nil || used + bytes > spare[turn]!.length { // the old one stays alive until its frame is done
            spare[turn] = device.makeBuffer(length: max(1 << 18, bytes * 3 / 2), options: .storageModeShared)
            used = 0
        }
        guard let buffer = spare[turn] else { return nil }
        defer { used = (used + bytes + 255) & ~255 }
        g.setVertexBuffer(buffer, offset: used, index: 0)
        return ((buffer.contents() + used).bindMemory(to: Stamp.self, capacity: count), used)
    }

    /// Neighbors at the same level go in one call, which keeps the order.
    private func inRuns(_ count: Int, by level: (Int) -> Int, _ use: (Range<Int>, Int) -> Void) {
        var start = 0
        while start < count {
            let l = level(start)
            var end = start + 1
            while end < count, level(end) == l { end += 1 }
            use(start ..< end, l)
            start = end
        }
    }

    private func stamp(_ mesh: Mesh?, _ run: Range<Int>, _ offset: Int, _ g: any MTLRenderCommandEncoder) {
        guard let mesh else { return }
        g.setVertexBuffer(mesh.corners, offset: 0, index: 2)
        g.setVertexBufferOffset(offset + run.lowerBound * MemoryLayout<Stamp>.stride, index: 0)
        g.drawIndexedPrimitives(type: .triangle, indexCount: mesh.count, indexType: .uint32, indexBuffer: mesh.indices, indexBufferOffset: 0, instanceCount: run.count)
    }
}

private extension RGB {
    /// Red in the lowest byte, as Metal unpacks it.
    func packed(_ alpha: Double = 1) -> UInt32 { value >> 16 & 255 | value & 0xFF00 | (value & 255) << 16 | UInt32((min(1, max(0, alpha)) * 255).rounded()) << 24 }
}
private extension Scene.Edges {
    func colors(alpha: Double) -> [[UInt32]] { colors.map { $0.map { $0.packed(alpha) } } }
}
