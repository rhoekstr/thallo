import CoreGraphics
import Foundation

/// One copy of the drawing. Matches the records written by export.mjs and read by the Metal code.
struct Copy { var x, y, scale, turn, flip, lineWidth, alpha: Float; var color: UInt32 }
/// One point of a finished line. A width of 0 means no line leads to this point.
struct Point { var x, y, lineWidth: Float; var color: UInt32 }

struct Frame: Decodable { let count, offset: Int; let gradient: [UInt32]?; let spin: [Float]? }
struct Line: Decodable { let closed: Bool; let points: [[CGFloat]] }

struct TestScene: Decodable {
    let set, name, kind, all, body, veins: String
    let ground: UInt32
    let fill, far: Bool
    let reach: CGFloat
    let frames: [Frame]
    var isCopies: Bool { kind == "copies" }
}

/// All scenes, with the numbers for every frame left in one mapped file.
final class SceneFile {
    private struct Contents: Decodable { let width, height: CGFloat; let scenes: [TestScene] }
    let size: CGSize
    let scenes: [TestScene]
    private let data: Data

    init() throws {
        guard let list = Bundle.main.url(forResource: "scenes", withExtension: "json"),
              let numbers = Bundle.main.url(forResource: "scenes", withExtension: "bin") else { throw CocoaError(.fileNoSuchFile) }
        let contents = try JSONDecoder().decode(Contents.self, from: Data(contentsOf: list))
        size = CGSize(width: contents.width, height: contents.height)
        scenes = contents.scenes
        data = try Data(contentsOf: numbers) // read into memory now, so no frame waits for the disk
    }

    func records<T>(_ frame: Frame, as type: T.Type, _ use: (UnsafeBufferPointer<T>) -> Void) {
        data.withUnsafeBytes { raw in
            let part = UnsafeRawBufferPointer(rebasing: raw[frame.offset ..< frame.offset + frame.count * MemoryLayout<T>.stride])
            use(part.bindMemory(to: T.self))
        }
    }

    /// Fills a screen of any size, keeping proportions.
    func cover(_ screen: CGSize) -> CGFloat { max(screen.width / size.width, screen.height / size.height) }
}

extension Copy {
    var transform: CGAffineTransform {
        let a = CGFloat(cos(turn) * scale), b = CGFloat(sin(turn) * scale), f = CGFloat(flip)
        return CGAffineTransform(a: a * f, b: b * f, c: -b, d: a, tx: CGFloat(x), ty: CGFloat(y))
    }
}

extension CGPath {
    /// Reads the four commands the engine writes: M, L, C and Z.
    static func make(_ text: String) -> CGPath {
        let path = CGMutablePath()
        let scanner = Scanner(string: text)
        scanner.charactersToBeSkipped = CharacterSet(charactersIn: " ,")
        func point() -> CGPoint { CGPoint(x: scanner.scanDouble() ?? 0, y: scanner.scanDouble() ?? 0) }
        while let command = scanner.scanCharacter() {
            switch command {
            case "M": path.move(to: point())
            case "L": path.addLine(to: point())
            case "C": let a = point(), b = point(); path.addCurve(to: point(), control1: a, control2: b)
            case "Z": path.closeSubpath()
            default: assertionFailure("Unknown path command \(command)")
            }
        }
        return path
    }
}

func parts(_ color: UInt32) -> (red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
    func part(_ shift: UInt32) -> CGFloat { CGFloat(color >> shift & 255) / 255 }
    return (part(0), part(8), part(16), part(24))
}

/// Splits points into runs that share a color and width, each as one path.
func runs(_ points: UnsafeBufferPointer<Point>, _ draw: (CGPath, CGFloat, UInt32) -> Void) {
    var path = CGMutablePath(), color: UInt32 = 0, width: Float = 0
    for (i, p) in points.enumerated() {
        guard p.lineWidth == 0 else { path.addLine(to: CGPoint(x: CGFloat(p.x), y: CGFloat(p.y))); width = p.lineWidth; continue }
        let next = i + 1 < points.count ? points[i + 1].lineWidth : 0
        if !path.isEmpty, p.color != color || next != width { draw(path, CGFloat(width), color); path = CGMutablePath() }
        color = p.color
        path.move(to: CGPoint(x: CGFloat(p.x), y: CGFloat(p.y)))
    }
    if !path.isEmpty { draw(path, CGFloat(width), color) }
}
