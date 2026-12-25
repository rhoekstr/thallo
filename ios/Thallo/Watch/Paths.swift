import CoreGraphics
import ThalloEngine

extension CGPoint { nonisolated init(_ p: Point) { self.init(x: p.x, y: p.y) } }

extension CGPath {
    nonisolated static func outlines(_ outlines: [Outline], scale: Double = 1) -> CGPath {
        let path = CGMutablePath()
        for command in outlines.lazy.flatMap(\.path) {
            switch command {
            case .move(let p): path.move(to: CGPoint(p * scale))
            case .line(let p): path.addLine(to: CGPoint(p * scale))
            case .curve(let a, let b, let to): path.addCurve(to: CGPoint(to * scale), control1: CGPoint(a * scale), control2: CGPoint(b * scale))
            case .close: path.closeSubpath()
            }
        }
        return path
    }
}

/// Edge of edges as paths.
nonisolated enum EdgePath {
    typealias Segment = Scene.Edges.Segment
    /// Short paths of one color each, by side and then part, which is the order to lay them down in.
    static func grouped(_ segments: [Segment], longest: Int) -> [(path: CGPath, side: Int, part: Int)] {
        var out: [(path: CGPath, side: Int, part: Int)] = []
        for (_, all) in Dictionary(grouping: segments, by: { $0.side * 100 + $0.part }).sorted(by: { $0.key < $1.key }) {
            for start in stride(from: 0, to: all.count, by: longest) {
                out.append((line(all[start ..< min(all.count, start + longest)]), all[0].side, all[0].part))
            }
        }
        return out
    }
    /// The whole way around, for filling.
    static func loop(_ segments: [Segment]) -> CGPath {
        let path = CGMutablePath()
        for s in segments { if path.isEmpty { path.move(to: CGPoint(s.from)) }; path.addLine(to: CGPoint(s.to)) }
        if !path.isEmpty { path.closeSubpath() }
        return path
    }
    private static func line(_ segments: ArraySlice<Segment>) -> CGPath {
        let path = CGMutablePath()
        for s in segments {
            let from = CGPoint(s.from)
            if path.isEmpty || path.currentPoint != from { path.move(to: from) }
            path.addLine(to: CGPoint(s.to))
        }
        return path
    }
}
