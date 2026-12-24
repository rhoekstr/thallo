import Foundation

/// A place on the drawing or the screen. x runs right and y runs down.
public typealias Point = SIMD2<Double>

let fullTurn = Double.pi * 2

func clamp(_ v: Double, _ low: Double, _ high: Double) -> Double { max(low, min(high, v)) }
func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
func ease(_ t: Double) -> Double { 1 - pow(1 - clamp(t, 0, 1), 3) }

/// Rounds halves up, as JavaScript does. Swift rounds them away from zero.
func roundUp(_ v: Double) -> Int { let low = v.rounded(.down); return Int(v - low >= 0.5 ? low + 1 : low) }
/// The remainder, never negative.
func wrap(_ v: Double, _ n: Double) -> Double { (v.truncatingRemainder(dividingBy: n) + n).truncatingRemainder(dividingBy: n) }
func wrap(_ v: Int, _ n: Int) -> Int { (v % n + n) % n }

/// Rounds to a number of decimals as JavaScript's toFixed does: exact halves go away from zero.
func fixed(_ v: Double, _ digits: Int) -> Double {
    let unit = pow(10, Double(digits)), scaled = v * unit
    let isExactHalf = (-scaled).addingProduct(v, unit) == 0 && abs(scaled.truncatingRemainder(dividingBy: 1)) == 0.5
    return isExactHalf ? scaled.rounded(.toNearestOrAwayFromZero) / unit : Double(String(format: "%.\(digits)f", v))!
}

extension SIMD2<Double> {
    var length: Double { hypot(x, y) }
    func distance(to other: Self) -> Double { (self - other).length }
    /// Turned and scaled by a complex number, held as (cos, sin) × scale.
    func times(_ q: Self) -> Self { Self(x * q.x - y * q.y, x * q.y + y * q.x) }
    static func polar(_ angle: Double, _ length: Double = 1) -> Self { Self(cos(angle) * length, sin(angle) * length) }
}

/// The smallest upright box around some points.
struct Bounds {
    private(set) var low = Point(1e9, 1e9), high = Point(-1e9, -1e9)
    mutating func add(_ p: Point) { low = pointwiseMin(low, p); high = pointwiseMax(high, p) }
    var middle: Point { (low + high) / 2 }
    var size: Point { high - low }
}
