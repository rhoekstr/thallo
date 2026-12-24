import Foundation

/// Size, twist, and how each style moves. The bloom zooms and winds forever, the others turn.
/// After one period the shape is exactly where it began, so it can loop.
extension Look {
    /// Seeds the sunflower grows, and tiles the disk flies over, while z rises by 1.
    static let seeds = 3.0, flight = 0.22

    /// How much bigger each round of the bloom is than the last.
    var growth: Double { 1.16 + 1.5 * pow(size, 1.5) }
    var twistAngle: Double { twist * fullTurn / Double(copies) }

    private var turnRate: Double {
        switch style { case .kaleido: 0.35; case .shrink, .edges, .branches: 0.25; default: 0 }
    }
    func turned(_ z: Double) -> Double { z * turnRate }

    /// How far z runs before the shape repeats.
    public var period: Double {
        switch style {
        case .bloom, .whirl: 1
        case .sunflower: 13 / Self.seeds
        case .disk: 1 / Self.flight
        case .dragon: 4
        case .kaleido, .shrink, .branches: fullTurn / Double(copies) / turnRate
        case .edges: fullTurn / Double(min(copies, 12)) / turnRate
        }
    }

    /// The period, or longer where the colors take more time to repeat.
    public var loopLength: Double {
        if mix == .one { return period }
        if colorBy == .distance { return period * Double(max(1, roundUp(4 / period))) }
        guard style == .bloom, colorBy == .round else { return period }
        return mix == .two ? 2 : rainbow != .off ? 7 : 6
    }
}
