/// Everything one frame draws, in order, in pixels from the middle of the screen. Drawing code needs nothing else.
public struct Scene: Sendable {
    /// One copy of the drawing. Its transform is translate, rotate, scale, then mirror x when flip is -1.
    public struct Copy: Sendable {
        public var x, y, scale, rotation, flip, alpha: Double
        /// In the copy's own units, so multiply by scale for pixels.
        public var lineWidth: Double
        public var color: RGB
    }

    /// Finished lines, bent to fit a curved space. All points sit in one list to keep every frame light.
    public struct Curves: Sendable {
        public struct Line: Sendable { public let points: Range<Int>; public let isClosed: Bool }
        /// Where one copy goes in the curved space.
        public enum Bend: Sendable {
            /// Turn and scale by a complex number, then z → (az + b) / (b*z + a*).
            case disk(a: Point, b: Point, turn: Point)
            /// A place on the spiral grid, as distance along and angle around, and the copy's size on it.
            /// opening runs from 0, exactly where it was drawn, to 1.
            case whirl(along: Double, around: Double, size: Double, opening: Double)
        }
        /// What every copy in the space shares.
        public struct Space: Sendable {
            public internal(set) var radius = 1.0, isTall = false, middle = Point.zero, unit = 1.0
        }
        public struct Curve: Sendable {
            public let bend: Bend
            /// Uses every skip-th point of the drawing's lines, because small copies need fewer. 0 is for the finer lines.
            public let skip: Int
            /// Empty when the scene was asked not to bend lines.
            public let lines: Range<Int>
            public let scale, alpha: Double
            public internal(set) var lineWidth = 0.0
            public internal(set) var color = RGB.white
            /// What the color depends on: rounds out from the middle, and place among n copies or how far around as a part of 1.
            let round: Double, index, count: Int, around: Double?
        }
        public internal(set) var space = Space()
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
        public internal(set) var sketchColor = RGB.white
        public internal(set) var lineWidth = 0.0
        let sides: Int
        /// Too young to fill.
        let isYoung: Bool
        /// By side, then part.
        public internal(set) var colors: [[RGB]] = []
        public func color(_ s: Segment) -> RGB { colors[s.side][s.part] }
    }

    public enum Content: Sendable { case copies([Copy]), curves(Curves), edges(Edges) }

    /// Color by distance: draw the art as a mask over this gradient, spread evenly from the middle out to reach.
    public struct Gradient: Sendable { public let colors: [RGB]; public let reach: Double }

    public let content: Content
    /// How many rounds there are when fully grown.
    public let rounds: Int
    public let colorBy: ColorBy
    /// Fill bodies, then outline them in the ground color.
    public let isFilled: Bool
    /// The theme's seven colors. The first is the ground.
    public let palette: [RGB]
    public let gradient: Gradient?
    /// Half the shorter side of the screen, which is 1 in the drawing's units.
    public let unit: Double
}
