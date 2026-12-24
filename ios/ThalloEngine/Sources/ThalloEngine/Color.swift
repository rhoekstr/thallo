import Foundation

/// An sRGB color, 8 bits a channel.
public struct Color: Hashable, Sendable, Codable, CustomStringConvertible {
    /// 0xRRGGBB
    public let value: UInt32
    public static let white = Color(0xFFFFFF)

    public init(_ value: UInt32) { self.value = value }
    public init(from decoder: any Decoder) throws {
        let box = try decoder.singleValueContainer(), text = try box.decode(String.self)
        guard text.count == 7, text.first == "#", let value = UInt32(text.dropFirst(), radix: 16) else { throw DecodingError.dataCorruptedError(in: box, debugDescription: "Not a color: \(text)") }
        self.value = value
    }
    public func encode(to encoder: any Encoder) throws { var box = encoder.singleValueContainer(); try box.encode(description) }
    public var description: String { "#" + String(format: "%06x", value) }

    public var red: Double { Double(value >> 16 & 255) / 255 }
    public var green: Double { Double(value >> 8 & 255) / 255 }
    public var blue: Double { Double(value & 255) / 255 }

    /// How bright it looks, from 0 to 1.
    var brightness: Double { let c = linear; return 0.2126 * c.x + 0.7152 * c.y + 0.0722 * c.z }

    private var linear: SIMD3<Double> {
        func part(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return SIMD3(part(red), part(green), part(blue))
    }
    /// OKLab, where a blend halfway between two colors looks halfway.
    private var lab: SIMD3<Double> {
        let c = linear
        let l = cbrt(0.4122214708 * c.x + 0.5363325363 * c.y + 0.0514459929 * c.z), m = cbrt(0.2119034982 * c.x + 0.6806995451 * c.y + 0.1073969566 * c.z), s = cbrt(0.0883024619 * c.x + 0.2817188376 * c.y + 0.6299787005 * c.z)
        return SIMD3(0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s, 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s)
    }
    private init(lab c: SIMD3<Double>) {
        let l = pow(c.x + 0.3963377774 * c.y + 0.2158037573 * c.z, 3), m = pow(c.x - 0.1055613458 * c.y - 0.0638541728 * c.z, 3), s = pow(c.x - 0.0894841775 * c.y - 1.291485548 * c.z, 3)
        func part(_ v: Double) -> UInt32 {
            let v = max(0, v), light = v <= 0.0031308 ? 12.92 * v : 1.055 * pow(v, 1 / 2.4) - 0.055
            return UInt32(roundUp(clamp(light, 0, 1) * 255))
        }
        value = part(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s) << 16 | part(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s) << 8 | part(-0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s)
    }
    func mixed(with other: Color, _ t: Double) -> Color { let a = lab, b = other.lab; return Color(lab: a + (b - a) * t) }
}

/// Blends along a cyclic list of colors, in steps of 1/64, remembering each one.
struct Ramp {
    private struct Key: Hashable { let from, to: Color; let step: Int }
    private var known: [Key: Color] = [:]

    mutating func color(_ list: [Color], _ t: Double) -> Color {
        guard list.count > 1 else { return list[0] }
        let step = roundUp(wrap(t, 1) * Double(list.count) * 64), i = step / 64 % list.count, part = step % 64
        guard part > 0 else { return list[i] }
        let key = Key(from: list[i], to: list[(i + 1) % list.count], step: part)
        if let color = known[key] { return color }
        if known.count > 4000 { known.removeAll() }
        let color = key.from.mixed(with: key.to, Double(part) / 64)
        known[key] = color
        return color
    }
}
