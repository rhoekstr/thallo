import SwiftUI
import ThalloEngine

/// A button's shape, on a 24 by 24 grid. The paths are the web app's.
struct Icon {
    enum Paint { case ink, ground, color(RGB), fade }
    struct Layer {
        var path: Path
        /// nil for no line.
        var line: CGFloat? = 1.7
        var fill: Paint?
        var opacity = 1.0
    }
    var layers: [Layer]
    init(_ layers: [Layer]) { self.layers = layers }
    /// One path in ink.
    init(_ svg: String, line: CGFloat = 1.7) { layers = [Layer(path: Path(svg: svg), line: line)] }
}

/// Draws an icon inside a button, letting it run a little past the grid.
struct IconView: View {
    let icon: Icon, side: CGFloat, inset: CGFloat, ink: SwiftUI.Color, ground: SwiftUI.Color
    var body: some View {
        Canvas { g, size in
            let scale = (side - 2 * inset) / 24
            g.translateBy(x: (size.width - 24 * scale) / 2, y: (size.height - 24 * scale) / 2)
            g.scaleBy(x: scale, y: scale)
            for layer in icon.layers {
                g.opacity = layer.opacity
                switch layer.fill {
                case .ink: g.fill(layer.path, with: .color(ink))
                case .ground: g.fill(layer.path, with: .color(ground))
                case .color(let c): g.fill(layer.path, with: .color(SwiftUI.Color(c)))
                case .fade: g.fill(layer.path, with: .radialGradient(Gradient(colors: [ink, ink.opacity(0.08)]), center: CGPoint(x: 12, y: 12), startRadius: 0, endRadius: 10.5))
                case nil: break
                }
                if let line = layer.line { g.stroke(layer.path, with: .color(ink), style: StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round)) }
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

extension SwiftUI.Color {
    init(_ c: RGB) { self.init(.sRGB, red: c.red, green: c.green, blue: c.blue) }
}

nonisolated private func circle(_ x: Double, _ y: Double, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)) }
private extension Path {
    /// Turned around the middle of the grid, after an optional shrink toward it.
    nonisolated func turned(_ degrees: Double, scale: Double = 1, around center: CGPoint = CGPoint(x: 12, y: 12)) -> Path {
        applying(CGAffineTransform(translationX: center.x, y: center.y).rotated(by: degrees * .pi / 180).scaledBy(x: scale, y: scale).translatedBy(x: -center.x, y: -center.y))
    }
}
private func ring(_ n: Int, _ make: (Int, Double) -> Path) -> Path { (0 ..< n).reduce(into: Path()) { $0.addPath(make($1, Double($1) * 360 / Double(n))) } }

extension Icon {
    static let history = Icon("M3.700 8.800A9 9 0 1 1 3 12M3.200 3.600v5.300h5.300M12 7.300V12l3.300 2")
    static let save = Icon("M12 3v11.500M7.500 10.500 12 15l4.500-4.500M4 17v1.500A2.500 2.500 0 0 0 6.500 21h11a2.500 2.500 0 0 0 2.500-2.500V17")
    static let undo = Icon("M8 5 3.500 9.500 8 14M4 9.500h10a5.500 5.500 0 0 1 0 11h-3")
    static let redo = Icon("M16 5l4.500 4.500L16 14M20 9.500H10a5.500 5.500 0 0 0 0 11h3")
    static let reset = Icon([Layer(path: Path(svg: "M20.300 8.800A9 9 0 1 0 21 12M20.800 3.600v5.300h-5.300")), Layer(path: circle(12, 12, 2.2), line: nil, fill: .ink)])
    static let photo = Icon([Layer(path: screen), Layer(path: circle(8, 9.5, 1.8)), Layer(path: Path(svg: "M3 17l5.500-4.500 4 3 4-4.500 5 5"))])
    /// The awryLabs logo, a slanted Georgia "a" on a tile, as in the website's favicon.svg but in the theme's colors.
    static let awryLabs: Icon = {
        let font = CTFontCreateWithName("Georgia-Italic" as CFString, 24, nil), size = 20.0 / 32
        var letter: UniChar = 97, glyph = CGGlyph(), advance = CGSize.zero
        CTFontGetGlyphsForCharacters(font, &letter, &glyph, 1)
        CTFontGetAdvancesForGlyphs(font, .horizontal, &glyph, &advance, 1)
        // the favicon is 32 wide with the letter centered on a baseline at 24
        var place = CGAffineTransform(translationX: 2, y: 2).scaledBy(x: size, y: size).translatedBy(x: 16 - advance.width / 2, y: 24).scaledBy(x: 1, y: -1)
        let a = CTFontCreatePathForGlyph(font, glyph, &place).map { Path($0) } ?? Path()
        return Icon([Layer(path: Path(roundedRect: CGRect(x: 2, y: 2, width: 20, height: 20), cornerRadius: 7 * size), line: nil, fill: .ink), Layer(path: a, line: nil, fill: .ground)])
    }()
    static let movie = Icon([Layer(path: box(2, 6, 13.5, 12, 3)), Layer(path: Path(svg: "M15.500 10.700 21.500 7.200v9.600l-6-3.500"))])
    private static let screen = box(2.5, 4, 19, 16, 3)
    private static func box(_ x: Double, _ y: Double, _ width: Double, _ height: Double, _ radius: Double) -> Path { Path(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: radius, style: .circular) }
    static let motion = Icon("M12 12V3.500a5.500 5.500 0 0 1 5.500 5.500ZM12 12h8.500a5.500 5.500 0 0 1-5.500 5.500ZM12 12v8.500A5.500 5.500 0 0 1 6.500 15ZM12 12H3.500A5.500 5.500 0 0 1 9 6.500Z")
    static let everyStyle = Icon([Layer(path: (0 ..< 9).reduce(into: Path()) { $0.addRoundedRect(in: CGRect(x: 2.5 + 7 * Double($1 % 3), y: 2.5 + 7 * Double($1 / 3), width: 5, height: 5), cornerSize: CGSize(width: 1.5, height: 1.5)) }, line: nil, fill: .ink)])
    static let shuffle: Icon = {
        let card = Path(roundedRect: CGRect(x: 7, y: 4, width: 10, height: 14.5), cornerRadius: 2, style: .circular), hand = CGPoint(x: 12, y: 22)
        return Icon([-24.0, 0, 24].map { Layer(path: card.turned($0, around: hand), fill: .ground) } + [Layer(path: Path(svg: "M12 8.800l1.900 2.500-1.900 2.500-1.900-2.500Z").turned(24, around: hand), line: nil, fill: .ink)])
    }()

    static let styles: [Style: Icon] = {
        let petal = Path(svg: "M12 12C9 9 9.500 3.500 12 1.500 14.500 3.500 15 9 12 12Z"), curl = Path(svg: "M12 12C12 7 9.500 5.500 7 5.500a5.200 5.200 0 0 0 0 10.400 3.600 3.600 0 0 0 .2-7.100 2.200 2.200 0 0 0-.4 4.300")
        let twig = Path(svg: "M12 12V6.300M12 6.300 9.300 3.600M12 6.300l2.700-2.700M9.300 3.600 9.500 1.500M9.300 3.600 7.300 3.400M14.700 3.600l-.2-2.100M14.700 3.600l2-.2"), golden = 2 * Double.pi * (1 - 1 / 1.6180339887)
        let seeds = (0 ..< 34).reduce(into: Path()) { let r = 1.85 * (Double($1) + 0.4).squareRoot(), a = Double($1) * golden; $0.addPath(circle(12 + r * cos(a), 12 + r * sin(a), 0.55 + r * 0.055)) }
        return [
            .bloom: Icon([Layer(path: ring(6) { petal.turned($1) }), Layer(path: ring(6) { petal.turned($1 + 30, scale: 0.5) }, line: 1.3)]),
            .kaleido: Icon("M12 1.500 21 6.750v10.500L12 22.500 3 17.250V6.750ZM12 1.500v21M3 6.750l18 10.500M21 6.750 3 17.250"),
            .shrink: Icon([Layer(path: circle(12, 12, 4.6)), Layer(path: ring(6) { circle(12, 5.2, 2.2).turned($1) }), Layer(path: ring(6) { circle(12, 1.7, 0.9).turned($1) }, line: nil, fill: .ink)]),
            .edges: Icon("M1 18.500h4.200l2-3.500 2 3.500M9.200 18.500h0L7.200 15M1 18.500h4.200l2.050-3.600L5.200 11.300h4.100L12 6.500l2.700 4.800h4.100l-2.050 3.600 2.050 3.600H23"),
            .disk: Icon([Layer(path: circle(12, 12, 10.5)), Layer(path: Path(svg: "M4.600 4.600C9 9.500 9 14.500 4.600 19.400M19.400 4.600C15 9.500 15 14.500 19.400 19.400M4.600 4.600C9.500 9 14.500 9 19.400 4.600M4.600 19.400C9.500 15 14.500 15 19.400 19.400M1.800 9.500c1.800 1.600 1.800 3.400 0 5M22.200 9.500c-1.800 1.600-1.800 3.400 0 5M9.500 1.800c1.600 1.800 3.400 1.800 5 0M9.500 22.200c1.600-1.800 3.400-1.800 5 0"), line: 1.4)]),
            .sunflower: Icon([Layer(path: seeds, line: nil, fill: .ink)]),
            .whirl: Icon([Layer(path: curl), Layer(path: curl.turned(180))]),
            .dragon: Icon("M19.19 9.94L21.69 9.94L22 7.47L19.59 6.85L19.9 4.38L17.48 3.76L16.56 6.07L14.15 5.45L14.46 2.98L12.05 2.36L11.13 4.68L13.31 5.88L12.4 8.2L9.98 7.58L9.06 9.9L6.65 9.28L6.96 6.8L4.55 6.18L3.63 8.5L5.81 9.7L4.9 12.02L7.08 13.22L8.55 11.2L10.73 12.41L9.81 14.72L7.4 14.1L6.48 16.42L8.67 17.62L7.75 19.94L5.33 19.32L4.41 21.64L2 21.02L2.31 18.55", line: 1.9),
            .branches: Icon([Layer(path: ring(5) { twig.turned($1) }, line: 1.35)]),
        ]
    }()

    static func copies(_ n: Int) -> Icon { Icon([Layer(path: ring(n) { Path(svg: "M12 \(n > 10 ? 8 : 9.5)V2").turned($1) }), Layer(path: circle(12, 12, 1), line: nil, fill: .ink)]) }

    static let pens: [Pen: Icon] = [
        .thin: Icon("M2.500 15C6 5 9.500 5 12 12s6 7 9.500-3".smooth, line: 1), .mid: Icon("M2.500 15C6 5 9.500 5 12 12s6 7 9.500-3".smooth, line: 2.4),
        .bold: Icon("M3.500 15C6.500 6 9.500 5.500 12 12s5.500 6 8.500-3".smooth, line: 5), .fill: Icon([Layer(path: Path(svg: "M12 22C4.500 16 6 6 12 2c6 4 7.500 14 0 20Z"), fill: .ink)]),
    ]

    /// Three overlapping circles, on a round ground for a theme.
    static func trio(_ colors: [RGB], ground: RGB? = nil) -> Icon {
        let places = [(12.0, 8.3), (8.2, 14.8), (15.8, 14.8)]
        return Icon((ground.map { [Layer(path: circle(12, 12, 13.5), line: nil, fill: .color($0))] } ?? []) + zip(colors, places).map { Layer(path: circle($1.0, $1.1, 5.6), line: nil, fill: .color($0), opacity: 0.72) })
    }
    /// The colors in use, for the colors button.
    static func current(_ stops: [RGB], isRainbow: Bool) -> Icon {
        trio(stops.count == 1 ? [stops[0], stops[0], stops[0]] : stops.count == 2 ? [stops[0], stops[1], stops[0]] : isRainbow ? [stops[0], stops[2], stops[5]] : [stops[0], stops[1], stops[3]])
    }
    static func rainbow(_ colors: [RGB]) -> Icon {
        Icon(colors.enumerated().map { i, c in
            let r = 10.5 - Double(i) * 1.35, arch = Path { $0.addArc(center: CGPoint(x: 12, y: 18.5), radius: r, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false) }
            return Layer(path: arch.strokedPath(StrokeStyle(lineWidth: 1.45)), line: nil, fill: .color(c))
        })
    }

    static let mix: [Mix: Icon] = [
        .one: Icon([Layer(path: circle(12, 12, 6), line: nil, fill: .ink)]),
        .two: Icon([Layer(path: circle(12, 12, 8.5)), Layer(path: Path(svg: "M12 3.500a8.500 8.500 0 0 1 0 17Z"), fill: .ink)]),
        .blend: Icon((0 ..< 5).map { Layer(path: Path(svg: "M12 12V3a9 9 0 0 1 8.560 6.219Z").turned(Double($0) * 72), line: nil, fill: .ink, opacity: 0.2 * Double($0 + 1)) }),
    ]
    static let colorBy: [ColorBy: Icon] = {
        let petal = Path(svg: "M12 12C8.500 9 9.500 4 12 2.500 14.500 4 15.500 9 12 12Z")
        func petals(_ scale: Double, _ line: CGFloat) -> [Layer] { (0 ..< 6).map { Layer(path: petal.turned(Double($0) * 60, scale: scale), line: line, fill: $0 % 2 == 1 ? .ink : nil) } }
        return [
            .copy: Icon(petals(1, 1.3)),
            .round: Icon([Layer(path: circle(12, 12, 2.5), line: nil, fill: .ink), Layer(path: circle(12, 12, 6)), Layer(path: circle(12, 12, 10), line: 2.6)]),
            .distance: Icon([Layer(path: circle(12, 12, 10.5), line: nil, fill: .fade)]),
            .both: Icon([Layer(path: circle(12, 12, 10.5), line: 2)] + petals(0.72, 1.7 * 0.72)),
        ]
    }()
    static let moon = Icon("M20 14.500A8.500 8.500 0 1 1 9.500 4a7 7 0 0 0 10.500 10.500Z")
    static let sun = Icon([Layer(path: circle(12, 12, 4.3)), Layer(path: ring(8) { Path(svg: "M12 4.200V2").turned($1) })])
}

private extension String {
    /// The line icons use one S curve, whose first handle mirrors the last. Written out here, since the reader has no S.
    var smooth: String { replacing("12 12s6 7 9.500-3", with: "12 12C14.500 19 18 19 21.500 9").replacing("12 12s5.500 6 8.500-3", with: "12 12C14.500 18.500 17.500 18 20.500 9") }
}
