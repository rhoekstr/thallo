import Foundation
import Testing
@testable import ThalloEngine

/// fixtures/scenes.json, the output both apps must give.
struct Fixtures: Decodable, Sendable {
    struct Expected: Decodable, Sendable {
        let radius, tipAngle, half: Double
        let tip, base, middle: Point
        let path: String
        let linePointCounts: [Int]
    }
    struct Moment: Decodable, Sendable {
        let name, kind: String
        let progress, z: Double
        let count: Int
        let points: Int?
        let turn, lineWidth: Double?
        let sum: Sums
        let sample: [Item]
    }
    /// Named for copies, and a plain list for the rest.
    enum Sums: Decodable, Sendable {
        case named([String: Double]), list([Double])
        init(from decoder: any Decoder) throws {
            let box = try decoder.singleValueContainer()
            if let list = try? box.decode([Double].self) { self = .list(list) } else { self = .named(try box.decode([String: Double].self)) }
        }
        var values: [Double] { switch self { case .named(let n): [n["x"]!, n["y"]!, n["scale"]!]; case .list(let l): l } }
    }
    struct Item: Decodable, Sendable {
        let i: Int
        let color: RGB
        let x, y, scale, rotation, flip, alpha, lineWidth: Double?
        let first, last: Point?
        let p: [Double]?
        let side, part: Int?
    }
    struct Entry: Decodable, Sendable, CustomTestStringConvertible {
        let mode: Style
        let width, height: Double
        let copies: Int
        let colorBy: ColorBy
        let mix: Mix
        let zoom: Double?
        let rounds: Int
        let period, loop: Double
        let cases: [Moment]
        var testDescription: String { "\(mode.rawValue) \(Int(width))x\(Int(height)) \(copies) by \(colorBy.rawValue)\(zoom == nil ? "" : " up close")" }
    }
    let strokes: [[Point]]
    let sketch: Expected
    let scenes: [Entry]

    static let repository = URL(filePath: #filePath).appending(path: "../../../../..").standardized
    static func data(_ path: String) -> Data { try! Data(contentsOf: repository.appending(path: path)) }
    static let all = try! JSONDecoder().decode(Fixtures.self, from: data("fixtures/scenes.json"))
    static let design = try! Design(json: data("web/shared/design.json"))
    static let starters = try! Starters(json: data("web/shared/starters.json"))
}

extension Outline {
    /// The path as the web app writes it.
    var svg: String {
        func text(_ v: Double) -> String { let v = fixed(v, 3); return v == v.rounded() ? "\(Int(v))" : "\(v)" }
        func pair(_ p: Point) -> String { text(p.x) + " " + text(p.y) }
        return path.map {
            switch $0 {
            case .move(let p): "M" + pair(p)
            case .line(let p): "L" + pair(p)
            case .curve(let a, let b, let to): "C" + [a, b, to].map(pair).joined(separator: " ")
            case .close: "Z"
            }
        }.joined()
    }
}
