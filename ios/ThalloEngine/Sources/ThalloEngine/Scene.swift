/// Everything one frame draws, in order, in pixels from the middle of the screen. Drawing code needs nothing else.
public struct Scene: Sendable {
    /// One copy of the drawing. Its transform is translate, rotate, scale, then mirror x when flip is -1.
    public struct Copy: Sendable {
        public var x, y, scale, rotation, flip, alpha: Double
        /// In the copy's own units, so multiply by scale for pixels.
        public var lineWidth: Double
        public var color: Color
    }

    /// Finished lines, bent to fit a curved space. All points sit in one list to keep every frame light.
    public struct Curves: Sendable {
        public struct Line: Sendable { public let points: Range<Int>; public let isClosed: Bool }
        public struct Curve: Sendable {
            public let lines: Range<Int>
            public let scale, alpha: Double
            public internal(set) var lineWidth = 0.0
            public internal(set) var color = Color.white
            /// What the color depends on: rounds out from the middle, and place among n copies or how far around as a part of 1.
            let round: Double, index, count: Int, around: Double?
        }
        public internal(set) var points: [Point] = []
        public internal(set) var lines: [Line] = []
        public internal(set) var curves: [Curve] = []
    }

    /// One figure made of straight pieces, which turns as a whole.
    public struct Edges: Sendable {
        public struct Segment: Sendable { public var from, to: Point; public let side, part: Int }
        public internal(set) var segments: [Segment]
        /// The whole figure turns by this much around center.
        public internal(set) var turn = 0.0
        public internal(set) var center = Point.zero
        /// While growth begins, the user's own drawing fades out by this much on top.
        public internal(set) var sketchAlpha = 0.0
        public internal(set) var sketchColor = Color.white
        public internal(set) var lineWidth = 0.0
        let sides: Int
        /// Too young to fill.
        let isYoung: Bool
        var colors: [[Color]] = []
        public func color(_ s: Segment) -> Color { colors[s.side][s.part] }
    }

    public enum Content: Sendable { case copies([Copy]), curves(Curves), edges(Edges) }

    /// Color by distance: draw the art as a mask over this gradient, spread evenly from the middle out to reach.
    public struct Gradient: Sendable { public let colors: [Color]; public let reach: Double }

    public let content: Content
    /// How many rounds there are when fully grown.
    public let rounds: Int
    /// Fill bodies, then outline them in the ground color.
    public let isFilled: Bool
    /// The theme's seven colors. The first is the ground.
    public let palette: [Color]
    public let gradient: Gradient?
    /// Half the shorter side of the screen, which is 1 in the drawing's units.
    public let unit: Double
}
