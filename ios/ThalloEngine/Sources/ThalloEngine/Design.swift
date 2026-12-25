import Foundation

/// The values both apps share, read from web/shared/design.json.
public struct Design: Decodable, Sendable {
    public struct Theme: Decodable, Sendable {
        public let name: String
        /// Ground, surface, border, pill, accent, text, strong text.
        public let dark: [RGB]
        public let light: [RGB]?
    }
    public struct Names: Decodable, Sendable { public let styles: [Style: String], pens: [Pen: String], mix: [Mix: String], by: [ColorBy: String] }
    /// In milliseconds, apart from the three rates.
    public struct Timing: Decodable, Sendable { public let pause, rest, roundsPerSecond, growth, roundMin, roundMax, firstRoundSlower, replayFaster, hint: Double }
    /// How many times closer the camera can come, and how many milliseconds the way back takes.
    public struct Camera: Decodable, Sendable { public let closest, home: Double }
    public struct History: Decodable, Sendable { public let steps, looks: Int }
    public struct Spectrum: Decodable, Sendable { public let dark, light: [RGB] }

    public let styles: [Style]
    public let copies: [Int]
    public let names: Names
    public let pens: [Pen: Double]
    /// The look a new visitor starts with, and what reset returns to.
    public let defaults: Look
    public let timing: Timing
    public let camera: Camera
    public let history: History
    public let rainbow: [String]
    public let spectrum: Spectrum
    public let themes: [String: Theme]
    /// Theme keys in the order the file lists them, which is the order the menu shows. Decoding alone would lose it.
    public private(set) var themeOrder: [String] = []

    private enum CodingKeys: String, CodingKey { case styles, copies, names, pens, defaults, timing, camera, history, rainbow, spectrum, themes }

    public init(json: Data) throws {
        self = try JSONDecoder().decode(Design.self, from: json)
        let text = String(decoding: json, as: UTF8.self)
        guard let start = text.range(of: "\"themes\"")?.upperBound else { return }
        let places = themes.keys.map { (key: $0, at: text.range(of: "\"\($0)\"", range: start ..< text.endIndex)?.lowerBound ?? text.endIndex) }
        themeOrder = places.sorted { $0.at < $1.at }.map(\.key)
    }

    /// A theme's seven colors on the look's ground. Themes without a light side stay dark.
    public func palette(_ look: Look) -> [RGB] {
        guard let theme = themes[look.theme] ?? themes[defaults.theme] else { preconditionFailure("The shared design has no default theme") }
        return look.ground == .light ? theme.light ?? theme.dark : theme.dark
    }

    /// The colors the art cycles through.
    public func stops(_ look: Look) -> [RGB] {
        let palette = palette(look), isLight = palette[0].brightness > 0.3
        let bow = look.rainbow == .full ? (isLight ? spectrum.light : spectrum.dark)
            : rainbow.compactMap { themes[$0] }.map { (isLight ? $0.light ?? $0.dark : $0.dark)[4] }
        let hasRainbow = look.rainbow != .off
        switch look.mix {
        case .one: return [hasRainbow ? bow[0] : palette[4]]
        case .two: return hasRainbow ? [bow[0], bow[4]] : [palette[4], palette[6] == palette[4] ? palette[5] : palette[6]]
        case .blend: return hasRainbow ? bow : [2, 4, 5, 6, 5, 4].map { palette[$0] }
        }
    }
}

/// The starter drawings and the petal the ghost finger traces, read from web/shared/starters.json.
public struct Starters: Decodable, Sendable {
    public let starters: [[[Point]]]
    public let hint: [Point]
    public init(json: Data) throws { self = try JSONDecoder().decode(Starters.self, from: json) }
}
