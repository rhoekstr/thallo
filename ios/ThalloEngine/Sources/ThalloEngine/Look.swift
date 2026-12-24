public enum Style: String, Codable, CaseIterable, Sendable, CodingKeyRepresentable { case bloom, kaleido, shrink, edges, disk, sunflower, whirl, dragon, branches }
public enum Pen: String, Codable, CaseIterable, Sendable, CodingKeyRepresentable { case thin, mid, bold, fill }
public enum Mix: String, Codable, CaseIterable, Sendable, CodingKeyRepresentable { case one, two, blend }
public enum ColorBy: String, Codable, CaseIterable, Sendable, CodingKeyRepresentable { case copy, round, distance, both }
public enum Ground: String, Codable, CaseIterable, Sendable { case dark, light }

/// Which rainbow colors the art, if any. The shared data writes these as false, true and "full".
public enum Rainbow: Codable, Hashable, CaseIterable, Sendable {
    case off, soft, full

    public init(from decoder: any Decoder) throws {
        let value = try decoder.singleValueContainer()
        if let isOn = try? value.decode(Bool.self) { self = isOn ? .soft : .off; return }
        let name = try value.decode(String.self)
        guard name == "full" else { throw DecodingError.dataCorruptedError(in: value, debugDescription: "Unknown rainbow \(name)") }
        self = .full
    }
    public func encode(to encoder: any Encoder) throws {
        var value = encoder.singleValueContainer()
        if self == .full { try value.encode("full") } else { try value.encode(self == .soft) }
    }
}

/// Every option except the lines themselves.
public struct Look: Codable, Hashable, Sendable {
    public var style: Style
    /// How many copies.
    public var copies: Int
    /// Size and twist, from 0 to 1, remembered for each style.
    public var sizes, twists: [Style: Double]
    public var theme: String
    public var rainbow: Rainbow
    public var ground: Ground
    public var mix: Mix
    public var colorBy: ColorBy
    public var pen: Pen

    /// The short names used by the web app and web/shared/design.json.
    private enum CodingKeys: String, CodingKey { case style = "mode", copies = "n", sizes = "size", twists = "tw", theme, rainbow = "rain", ground, mix, colorBy = "by", pen }

    public var size: Double { get { sizes[style] ?? 0.5 } set { sizes[style] = newValue } }
    public var twist: Double { get { twists[style] ?? 0 } set { twists[style] = newValue } }
}
