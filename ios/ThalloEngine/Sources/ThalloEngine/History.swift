/// Every step the user took, for undo and redo, and every look tried on each drawing. Plain data: saving it is the app's job.
public struct History: Codable, Sendable {
    public struct Shape: Codable, Sendable { public let strokes: [[Point]]; public fileprivate(set) var looks: [Look] }
    public struct Step: Codable, Equatable, Sendable { public let shape: Int; public let look: Look }

    public private(set) var shapes: [Int: Shape] = [:]
    public private(set) var steps: [Step] = []
    /// The step on screen.
    public private(set) var at = -1
    private var next = 1
    public var isMotionOn: Bool
    /// The step before a drawing that has not grown yet. Until it grows, every line of it is a step of its own.
    private var before: Int?

    private enum CodingKeys: String, CodingKey { case shapes, steps, at, next, isMotionOn }

    public init(isMotionOn: Bool = true) { self.isMotionOn = isMotionOn }

    public var canUndo: Bool { at > 0 }
    public var canRedo: Bool { at < steps.count - 1 }
    /// Whether the drawing on screen has yet to grow.
    public var isDrawing: Bool { before != nil }
    /// The drawing on screen.
    public var strokes: [[Point]] { steps.indices.contains(at) ? shapes[steps[at].shape]?.strokes ?? [] : [] }
    /// Every look tried on the drawing on screen, oldest first. Empty until it grows.
    public var looks: [Look] { isDrawing || strokes.isEmpty ? [] : shapes[steps[at].shape]?.looks ?? [] }

    /// Adds a step, unless nothing changed. Steps that had been undone are dropped.
    /// - Returns: whether there is something new to save.
    @discardableResult public mutating func note(_ strokes: [[Point]], _ look: Look, limits: Design.History) -> Bool {
        var shape = steps.indices.contains(at) ? steps[at].shape : 0
        if shapes[shape]?.strokes != strokes {
            shape = next
            next += 1
            shapes[shape] = Shape(strokes: strokes, looks: [])
        }
        let step = Step(shape: shape, look: look)
        if steps.indices.contains(at), steps[at] == step { return false }
        steps = steps.prefix(at + 1) + [step]
        let extra = max(0, steps.count - limits.steps)
        steps.removeFirst(extra)
        before = before.map { max(-1, $0 - extra) }
        at = steps.count - 1
        if shapes[shape]?.looks.contains(look) == false {
            shapes[shape]?.looks.append(look)
            if let count = shapes[shape]?.looks.count, count > limits.looks { shapes[shape]?.looks.removeFirst() }
        }
        tidy()
        return true
    }

    /// A new drawing starts after the step on screen.
    public mutating func startDrawing() { before = at }

    /// The new drawing came to nothing, so the one on screen stays.
    public mutating func cancelDrawing() { before = nil }

    /// The drawing grows, so all its lines become one step.
    public mutating func joinLines() {
        guard let before, steps.indices.contains(at) else { return }
        steps = steps.prefix(before + 1) + [steps[at]]
        at = steps.count - 1
        self.before = nil
        tidy()
    }

    /// Goes back or forward.
    /// - Returns: the look to show, or nil at either end.
    public mutating func move(by d: Int) -> Look? {
        guard steps.indices.contains(at + d) else { return nil }
        at += d
        if let before, at <= before || strokes.isEmpty { self.before = nil }
        return steps[at].look
    }

    /// Forgets drawings no step leads to.
    private mutating func tidy() {
        let used = Set(steps.map(\.shape))
        shapes = shapes.filter { used.contains($0.key) }
    }

    /// Whether a saved history can be used as it is.
    public func isSound(_ design: Design) -> Bool {
        func isFine(_ look: Look) -> Bool { design.themes[look.theme] != nil && design.copies.contains(look.copies) && [look.sizes, look.twists].joined().map(\.value).allSatisfy { (0 ... 1).contains($0) } }
        return steps.indices.contains(at) && steps.allSatisfy { shapes[$0.shape] != nil && isFine($0.look) }
            && shapes.allSatisfy { $0.key < next && $0.value.looks.allSatisfy(isFine) && $0.value.strokes.allSatisfy { !$0.isEmpty && $0.allSatisfy { abs($0.x) < 100 && abs($0.y) < 100 } } }
    }
}
