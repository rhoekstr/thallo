import Metal
import UIKit

/// Metal: the graphics chip gets the drawing once as triangles, then a short list of where every copy goes.
final class MetalRenderer: UIView, Renderer {
    static let title = "Metal"
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metalLayer: CAMetalLayer { layer as! CAMetalLayer }

    private struct Settings { var toClipX, toClipY, spinX, spinY, spin, reach: Float; var ground, isFar: UInt32 }
    private struct Detail { let tolerance: Float; let corners, indices: MTLBuffer; let count: Int }

    private let device = MTLCreateSystemDefaultDevice()!
    private lazy var queue = device.makeCommandQueue()!
    private lazy var library = try! device.makeLibrary(source: shaderSource, options: nil)
    private lazy var copyPipeline = pipeline("copyCorner")
    private lazy var linePipeline = pipeline("lineCorner")
    private lazy var capsule = device.makeBuffer(bytes: [0, 1, 7, 1, 2, 7, 2, 6, 7, 2, 3, 6, 3, 5, 6, 3, 4, 5].map(UInt16.init), length: 36)!
    private var smoothing: MTLTexture?
    private var scene: TestScene?, file: SceneFile?, details: [Detail] = []
    private var spare: [MTLBuffer] = [], turn = 0
    private let free = DispatchSemaphore(value: 3)
    private let lock = NSLock()
    private var times: [Double] = []
    var chipTimes: [Double] { lock.withLock { times } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        metalLayer.device = device; metalLayer.pixelFormat = .bgra8Unorm; metalLayer.isOpaque = true
        metalLayer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
    }
    required init?(coder: NSCoder) { fatalError("Not used from a storyboard") }

    override func layoutSubviews() {
        super.layoutSubviews()
        let scale = window?.screen.scale ?? 3
        metalLayer.contentsScale = scale
        metalLayer.drawableSize = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: max(1, Int(metalLayer.drawableSize.width)), height: max(1, Int(metalLayer.drawableSize.height)), mipmapped: false)
        d.textureType = .type2DMultisample; d.sampleCount = 4; d.usage = .renderTarget; d.storageMode = .memoryless
        smoothing = device.makeTexture(descriptor: d)
    }

    private func pipeline(_ corner: String) -> MTLRenderPipelineState {
        let d = MTLRenderPipelineDescriptor()
        d.vertexFunction = library.makeFunction(name: corner); d.fragmentFunction = library.makeFunction(name: "paint"); d.rasterSampleCount = 4
        let c = d.colorAttachments[0]!
        c.pixelFormat = .bgra8Unorm; c.isBlendingEnabled = true
        c.sourceRGBBlendFactor = .sourceAlpha; c.destinationRGBBlendFactor = .oneMinusSourceAlpha
        c.sourceAlphaBlendFactor = .one; c.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        return try! device.makeRenderPipelineState(descriptor: d)
    }

    func load(_ scene: TestScene, from file: SceneFile) {
        (self.scene, self.file) = (scene, file)
        lock.withLock { times = [] }
        let body = CGPath.make(scene.body), outlines = scene.fill ? [body, .make(scene.veins)] : [CGPath.make(scene.all)]
        details = !scene.isCopies ? [] : [Float(0.0004), 0.0016, 0.0064, 0.025].map { (tolerance: Float) -> Detail in
            let mesh = LineMesh(outlines: outlines, fill: scene.fill ? body : nil, tolerance: tolerance)
            return Detail(tolerance: tolerance, corners: mesh.corners.withUnsafeBytes { device.makeBuffer(bytes: $0.baseAddress!, length: $0.count)! },
                          indices: mesh.indices.withUnsafeBytes { device.makeBuffer(bytes: $0.baseAddress!, length: $0.count)! }, count: mesh.indices.count)
        }
        let most = scene.frames.map { $0.count * (scene.isCopies ? MemoryLayout<Copy>.stride : MemoryLayout<Point>.stride) }.max() ?? 0
        spare = (0 ..< 3).map { _ in device.makeBuffer(length: most, options: .storageModeShared)! }
        _ = (copyPipeline, linePipeline, capsule)
    }

    func show(_ index: Int) {
        guard let scene, let file, let smoothing else { return }
        free.wait()
        guard let drawable = metalLayer.nextDrawable(), let commands = queue.makeCommandBuffer() else { free.signal(); return }
        let frame = scene.frames[index], zoom = Float(file.cover(bounds.size)), pixels = zoom * Float(metalLayer.contentsScale)
        let pass = MTLRenderPassDescriptor(), ground = parts(scene.ground)
        pass.colorAttachments[0].texture = smoothing; pass.colorAttachments[0].resolveTexture = drawable.texture
        pass.colorAttachments[0].loadAction = .clear; pass.colorAttachments[0].storeAction = .multisampleResolve
        pass.colorAttachments[0].clearColor = MTLClearColor(red: ground.red, green: ground.green, blue: ground.blue, alpha: 1)
        guard let g = commands.makeRenderCommandEncoder(descriptor: pass) else { free.signal(); return }
        let spin = frame.spin ?? [0, 0, 0]
        var settings = Settings(toClipX: 2 * zoom / Float(bounds.width), toClipY: -2 * zoom / Float(bounds.height), spinX: spin[0], spinY: spin[1], spin: spin[2], reach: Float(scene.reach), ground: scene.ground, isFar: scene.far ? 1 : 0)
        g.setVertexBytes(&settings, length: MemoryLayout<Settings>.stride, index: 1)
        g.setFragmentBytes(&settings, length: MemoryLayout<Settings>.stride, index: 1)
        var gradient = frame.gradient ?? [0]
        g.setFragmentBytes(&gradient, length: gradient.count * 4, index: 2)
        turn = (turn + 1) % spare.count
        let buffer = spare[turn]
        g.setVertexBuffer(buffer, offset: 0, index: 0)
        if scene.isCopies {
            g.setRenderPipelineState(copyPipeline)
            file.records(frame, as: Copy.self) { copies in
                buffer.contents().copyMemory(from: copies.baseAddress!, byteCount: copies.count * MemoryLayout<Copy>.stride)
                /// Small copies need fewer triangles. Neighbors in the list share a level, so order is kept with few draw calls.
                func level(_ c: Copy) -> Int { let need = 0.3 / (c.scale * pixels); return details.lastIndex { $0.tolerance <= need } ?? 0 }
                var start = 0
                while start < copies.count {
                    let l = level(copies[start]); var end = start + 1
                    while end < copies.count, level(copies[end]) == l { end += 1 }
                    g.setVertexBuffer(details[l].corners, offset: 0, index: 2)
                    g.drawIndexedPrimitives(type: .triangle, indexCount: details[l].count, indexType: .uint32, indexBuffer: details[l].indices, indexBufferOffset: 0, instanceCount: end - start, baseVertex: 0, baseInstance: start)
                    start = end
                }
            }
        } else {
            g.setRenderPipelineState(linePipeline)
            file.records(frame, as: Point.self) { points in
                buffer.contents().copyMemory(from: points.baseAddress!, byteCount: points.count * MemoryLayout<Point>.stride)
                g.drawIndexedPrimitives(type: .triangle, indexCount: 18, indexType: .uint16, indexBuffer: capsule, indexBufferOffset: 0, instanceCount: points.count - 1)
            }
        }
        g.endEncoding()
        commands.present(drawable)
        commands.addCompletedHandler { [free, lock, weak self] done in
            let time = done.gpuEndTime - done.gpuStartTime
            lock.withLock { self?.times.append(time) }
            free.signal()
        }
        commands.commit()
    }
}

/// Compiled when the test starts, so no Metal compiler has to be installed with Xcode.
private let shaderSource = """
#include <metal_stdlib>
using namespace metal;
struct Copy { float x, y, scale, turn, flip, lineWidth, alpha; uint color; };
struct Point { float x, y, lineWidth; uint color; };
struct Corner { float x, y, pushX, pushY, isOutline; };
struct Settings { float toClipX, toClipY, spinX, spinY, spin, reach; uint ground, isFar; };
struct Out { float4 position [[position]]; float2 place; float4 color [[flat]]; float usesGradient [[flat]]; };

static float2 turned(float2 p, float angle) { float c = cos(angle), s = sin(angle); return float2(c * p.x - s * p.y, s * p.x + c * p.y); }
static Out finish(float2 place, float4 color, bool gradient, constant Settings &s) {
    Out o; o.position = float4(place * float2(s.toClipX, s.toClipY), 0, 1); o.place = place; o.color = color; o.usesGradient = gradient; return o;
}

vertex Out copyCorner(uint id [[vertex_id]], uint which [[instance_id]], const device Copy *copies [[buffer(0)]],
                      constant Settings &s [[buffer(1)]], const device Corner *corners [[buffer(2)]]) {
    const device Copy &c = copies[which]; const device Corner &v = corners[id];
    float2 p = float2(v.x, v.y) + float2(v.pushX, v.pushY) * c.lineWidth * 0.5;
    bool outline = v.isOutline > 0.5;
    float4 color = unpack_unorm4x8_to_float(outline ? s.ground : c.color);
    color.a = c.alpha;
    return finish(turned(float2(p.x * c.flip, p.y), c.turn) * c.scale + float2(c.x, c.y), color, s.isFar && !outline, s);
}

/* One piece of line with rounded ends: eight corners around it. */
vertex Out lineCorner(uint id [[vertex_id]], uint which [[instance_id]], const device Point *points [[buffer(0)]], constant Settings &s [[buffer(1)]]) {
    const device Point &a = points[which]; const device Point &b = points[which + 1];
    if (b.lineWidth == 0) { Out o = {}; o.position = float4(2, 2, 2, 1); return o; }
    const float2 shape[8] = {{0, 1}, {0, -1}, {-0.8, -0.55}, {-0.8, 0.55}, {0.8, -0.55}, {0.8, 0.55}, {0, 0}, {0, 0}};
    float2 from = float2(a.x, a.y), to = float2(b.x, b.y), d = to - from;
    float l = length(d); d = l > 1e-6 ? d / l : float2(1, 0);
    /* around the piece: start-left, start cap, start cap, start-right, end-right, end cap, end cap, end-left */
    const uint pick[8] = {0, 3, 2, 1, 1, 4, 5, 0};
    float2 o = shape[pick[id]];
    float2 p = (id < 4 ? from : to) + (d * o.x + float2(-d.y, d.x) * o.y) * b.lineWidth * 0.5;
    float2 center = float2(s.spinX, s.spinY);
    return finish(turned(p - center, s.spin) + center, unpack_unorm4x8_to_float(b.color), s.isFar, s);
}

fragment float4 paint(Out in [[stage_in]], constant Settings &s [[buffer(1)]], constant uint *gradient [[buffer(2)]]) {
    if (in.usesGradient < 0.5) return in.color;
    float at = clamp(length(in.place) / s.reach, 0.0, 1.0) * 48.0; uint i = min(uint(at), 47u);
    return float4(mix(unpack_unorm4x8_to_float(gradient[i]).rgb, unpack_unorm4x8_to_float(gradient[i + 1]).rgb, at - float(i)), in.color.a);
}
"""
