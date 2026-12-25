import QuartzCore
import ThalloEngine
import UIKit

/// Everything the app is doing right now: the drawing, its look, how far it has grown and moved, and the open menu.
/// The interface watches the first group. The rest changes every frame, so nothing watches it.
@Observable final class Studio {
    private(set) var look: Look
    private(set) var hasDrawing = false
    private(set) var menu: Menu?
    private(set) var isMotionOn = !UIAccessibility.isReduceMotionEnabled
    /// A line is under the finger, so the buttons step aside.
    private(set) var isDrawing = false
    private(set) var isGrowing = false
    private(set) var layout = Layout(size: CGSize(width: 390, height: 844), safeArea: .zero)

    @ObservationIgnored let design: Design
    @ObservationIgnored let starters: Starters
    @ObservationIgnored let engine: Engine
    /// Asks the screen for another frame.
    @ObservationIgnored var ask: () -> Void = {}

    @ObservationIgnored private var strokes: [[Point]] = []
    @ObservationIgnored private var line: [Point]?
    /// The measured drawing, with the line under the finger.
    @ObservationIgnored private var sketch: Sketch?
    /// Rounds grown, how many there are, and seconds for each while growing.
    @ObservationIgnored private var growth = 0.0
    @ObservationIgnored private var rounds = 0.0
    @ObservationIgnored private var pace: Double?
    /// When the finger came up, while the pause runs. Infinity holds the pause while a finger is down.
    @ObservationIgnored private var liftedAt: Double?
    @ObservationIgnored private var restedAt = 0.0
    /// How far the finished piece has moved, and its speed, easing in and out.
    @ObservationIgnored private var motion = 0.0
    @ObservationIgnored private var speed = 0.0
    @ObservationIgnored private var lastFrame = 0.0
    /// For checks: stay at one moment.
    @ObservationIgnored private var isHeld = false
    @ObservationIgnored private let tap = UIImpactFeedbackGenerator(style: .light)

    private var isStill: Bool { UIAccessibility.isReduceMotionEnabled }
    private var now: Double { CACurrentMediaTime() }
    var isPausing: Bool { liftedAt != nil }

    init() {
        func shared(_ name: String) -> Data {
            guard let url = Bundle.main.url(forResource: name, withExtension: "json"), let data = try? Data(contentsOf: url) else { fatalError("\(name).json is missing from the app") }
            return data
        }
        do { (design, starters) = (try Design(json: shared("design")), try Starters(json: shared("starters"))) } catch { fatalError("The shared design does not read: \(error)") }
        engine = Engine(design: design)
        look = design.defaults
        #if DEBUG
        loadDemo()
        #endif
    }

    // MARK: The frame

    struct Frame { var scene: Scene?; var sketch: Sketch?; var marks: [Mark]; var ground: RGB; var needsAnother: Bool }

    func frame(at time: Double) -> Frame {
        let timing = design.timing
        if let lifted = liftedAt, line == nil, time - lifted >= timing.pause / 1000 { liftedAt = nil; begin() }
        if let pace {
            growth += min(0.05, time - lastFrame) / (growth < 1 ? pace * timing.firstRoundSlower : pace)
            if growth >= rounds { growth = rounds; restedAt = time; stopGrowing() }
        }
        let isCalm = !isHeld && !strokes.isEmpty && pace == nil && liftedAt == nil && line == nil, step = min(0.05, max(0, time - lastFrame))
        if isCalm {
            let goal = isMotionOn && time - restedAt > timing.rest / 1000 ? 1.0 : 0
            speed += min(step * 0.7, max(-step * 1.4, goal - speed))
            motion += step * timing.roundsPerSecond * speed
        }
        lastFrame = time
        let scene = makeScene()
        if let scene { rounds = Double(scene.rounds) }
        let isInviting = strokes.isEmpty && line == nil && !isStill
        return Frame(scene: scene, sketch: sketch, marks: marks(at: time), ground: design.palette(look)[0], needsAnother: pace != nil || liftedAt != nil || (isCalm && (isMotionOn || speed > 0)) || isInviting)
    }

    private func makeScene() -> Scene? {
        guard let sketch else { return nil }
        return engine.scene(sketch, look, growth: growth, motion: motion, width: layout.size.width, height: layout.size.height, bendsLines: false)
    }
    private func measure() { if let scene = makeScene() { rounds = Double(scene.rounds) } }
    private func stopGrowing() { pace = nil; if isGrowing { isGrowing = false } }
    private func startOver() { growth = 0; motion = 0; speed = 0 }

    /// Grows from the drawing outward, one round at a time.
    func begin(faster: Double = 1) {
        guard !strokes.isEmpty else { ask(); return }
        liftedAt = nil
        startOver()
        measure()
        if isStill { growth = rounds; restedAt = now; stopGrowing() } else {
            let t = design.timing
            pace = min(t.roundMax, max(t.roundMin, t.growth / rounds)) / 1000 / faster
            isGrowing = true
        }
        lastFrame = now
        tap.impactOccurred()
        ask()
    }

    /// Shows a change at once, without growing again.
    private func settle() {
        guard !isHeld else { ask(); return }
        measure()
        if pace == nil { growth = rounds }
        lastFrame = now
        ask()
    }

    func resize(_ size: CGSize, safeArea: UIEdgeInsets) {
        guard size.width > 0, size.height > 0, layout.size != size || layout.safeArea != safeArea else { return }
        layout = Layout(size: size, safeArea: safeArea)
        if liftedAt != nil || pace != nil || strokes.isEmpty { ask() } else { settle() }
    }

    // MARK: Drawing

    /// Where the finger is, in the drawing's units: half the shorter side is 1, from the middle of the screen.
    private var unit: Double { min(layout.size.width, layout.size.height) / 2 }

    /// Holds the pause while a finger is down.
    func hold() { if liftedAt != nil { liftedAt = .infinity } }
    /// The finger left without drawing.
    func release() { if liftedAt != nil { liftedAt = now; ask() } }

    /// A new line after growth has started begins a new drawing. Within the pause it adds to this one.
    func startLine(_ p: Point) {
        if liftedAt == nil { strokes = [] }
        stopGrowing()
        startOver()
        line = [p]
        isDrawing = true
        remeasure()
    }
    func extendLine(_ points: [Point]) {
        guard var line else { return }
        for p in points where (p - line[line.count - 1]).size * unit > 2 { line.append(p) }
        self.line = line
        remeasure()
    }
    func endLine() {
        guard let line else { return }
        strokes.append(line)
        cancelLine()
        startOver()
        liftedAt = now
    }
    func cancelLine() { line = nil; isDrawing = false; remeasure() }
    private func remeasure() {
        sketch = Sketch(strokes + (line.map { [$0] } ?? []))
        if hasDrawing != !strokes.isEmpty { hasDrawing = !strokes.isEmpty }
        ask()
    }

    // MARK: Size and twist

    var canTune: Bool { !strokes.isEmpty && liftedAt == nil && line == nil }
    var tuning: (size: Double, twist: Double) { (look.size, look.twist) }

    /// Shows a new size and twist at once. A twist past a full turn comes around again.
    func tune(size: Double, twist: Double) {
        look.size = min(1, max(0, size))
        if look.style != .edges { look.twist = twist - twist.rounded(.down) }
        stopGrowing()
        measure()
        growth = rounds
        ask()
    }

    /// The ring's handle, in points from the middle of the screen. nil while the ring is hidden.
    var knob: Point? {
        guard menu == .style, !strokes.isEmpty else { return nil }
        let dial = layout.filled(design, look).dial, r = unit * (0.22 + 0.6 * look.size) * dial.scale, a = look.twist * 2 * .pi - .pi / 2
        return Point(cos(a) * r, sin(a) * r + dial.y)
    }
    /// Distance is size, angle is twist.
    func dragKnob(to p: Point) {
        let dial = layout.filled(design, look).dial, d = Point(p.x, p.y - dial.y)
        tune(size: (d.size / unit / dial.scale - 0.22) / 0.6, twist: (atan2(d.y, d.x) + .pi / 2) / (2 * .pi))
    }

    // MARK: Controls

    /// Opens a menu, or closes it if it is the open one.
    func toggle(_ menu: Menu) { self.menu = self.menu == menu ? nil : menu; ask() }
    func closeMenu() { if menu != nil { menu = nil; ask() } }

    /// Changes how it looks, in place.
    private func restyle(_ change: (inout Look) -> Void) { change(&look); if liftedAt == nil { settle() } else { ask() } }
    /// Changes its shape, and grows it again.
    private func regrow(_ change: (inout Look) -> Void) { change(&look); if liftedAt == nil { begin(faster: design.timing.replayFaster) } }

    func press(_ control: Control) {
        switch control {
        case .menu(let menu): toggle(menu)
        case .everyStyle: closeMenu()
        case .motion:
            closeMenu()
            isMotionOn.toggle()
            if isMotionOn { restedAt = -.infinity }
            ask()
        case .shuffle:
            closeMenu()
            if strokes.isEmpty, let shape = starters.starters.randomElement() { strokes = shape; remeasure() }
            liftedAt = nil
            regrow { $0 = $0.shuffled(themes: design.themeOrder) }
        case .rainbow(let rainbow): restyle { $0.rainbow = rainbow; if $0.mix == .one { $0.mix = .blend } }
        case .theme(let theme): restyle { $0.rainbow = .off; $0.theme = theme }
        case .mix(let mix): restyle { $0.mix = mix }
        case .colorBy(let by): restyle { $0.colorBy = by }
        case .ground: restyle { $0.ground = $0.ground == .light ? .dark : .light }
        case .style(let style): regrow { $0.style = style }
        case .copies(let n): regrow { $0.copies = n }
        case .pen(let pen): restyle { $0.pen = pen }
        }
    }

    // MARK: Quiet marks

    private func marks(at time: Double) -> [Mark] {
        let t = design.palette(look), ink = t[6] == t[4] ? t[5] : t[6]
        var out: [Mark] = []
        func dot(_ p: Point, _ r: Double, _ alpha: Double, _ color: RGB? = nil) { out.append(Mark(points: [p], width: 2 * r, color: color ?? ink, alpha: alpha)) }
        func arc(_ center: Point, _ r: Double, from start: Double, turn: Double) -> [Point] {
            (0 ... 72).map { let a = start + turn * Double($0) / 72; return Point(center.x + cos(a) * r, center.y + sin(a) * r) }
        }
        /// All the dashes share an order, so they count as one line.
        func dashes(_ p: [Point], on: Double, off: Double, width: Double, alpha: Double) {
            for piece in split(p, on: on, off: off) { out.append(Mark(points: piece, width: width, color: ink, alpha: alpha)) }
        }
        if strokes.isEmpty, line == nil { // nothing drawn yet: a ghost finger shows how
            let c = isStill ? 0.8 : (time / (design.timing.hint / 1000)).truncatingRemainder(dividingBy: 1), alpha = isStill ? 0.4 : 0.42 * min(1, max(0, (1 - c) / 0.2))
            let m = max(1, Int((min(1, c / 0.6) * 60).rounded())), trail = starters.hint.prefix(m + 1).map { $0 * unit }
            dot(.zero, 4, 0.5)
            dashes(trail, on: 1, off: 9, width: 3, alpha: alpha)
            dot(trail[trail.count - 1], 15, alpha * 0.6)
        } else if line != nil || liftedAt != nil {
            dot(.zero, 3.5, 0.5)
            if let lifted = liftedAt, line == nil {
                let part = min(1, max(0, (time - lifted) / (design.timing.pause / 1000)))
                if part > 0 { out.append(Mark(points: arc(.zero, 11, from: -.pi / 2, turn: 2 * .pi * part), width: 2, color: ink, alpha: 0.6)) }
            }
        }
        if let knob {
            let middle = Point(0, layout.filled(design, look).dial.y), r = (knob - middle).size, a = atan2(knob.y - middle.y, knob.x)
            dashes([middle, knob] + (look.style == .edges ? [] : arc(middle, r, from: a, turn: 2 * .pi)), on: 2, off: 6, width: 1.5, alpha: 0.55)
            dot(knob, 17, 0.75, t[0])
            out.append(Mark(points: arc(knob, 17, from: 0, turn: 2 * .pi), width: 2.5, color: ink, alpha: 1))
            dot(knob, 5, 1)
        }
        return out
    }

    /// Cuts a line into dashes.
    private func split(_ p: [Point], on: Double, off: Double) -> [[Point]] {
        var out: [[Point]] = [], piece = [p[0]], isOn = true, left = on
        for (a, b) in zip(p, p.dropFirst()) {
            let length = (b - a).size
            var at = 0.0
            while length - at > left {
                at += left
                let q = a + (b - a) * (at / length)
                if isOn { out.append(piece + [q]) } else { piece = [q] }
                isOn.toggle()
                left = isOn ? on : off
            }
            left -= length - at
            if isOn { piece.append(b) }
        }
        return isOn ? out + [piece] : out
    }
}

extension Point {
    var size: Double { hypot(x, y) }
}

#if DEBUG
extension Studio {
    /// For checks: THALLO_DEMO names a file with a drawing, a look, a menu, and a moment to hold still at.
    private struct Demo: Decodable { let strokes: [[Point]]; let look: Look; var menu: Menu?; var growth, motion: Double?; var isMoving: Bool? }

    private func loadDemo() {
        guard let path = ProcessInfo.processInfo.environment["THALLO_DEMO"], let data = FileManager.default.contents(atPath: path), let demo = try? JSONDecoder().decode(Demo.self, from: data) else { return }
        (strokes, look, menu, isMotionOn) = (demo.strokes, demo.look, demo.menu, demo.isMoving ?? false)
        sketch = Sketch(strokes)
        hasDrawing = !strokes.isEmpty
        restedAt = -.infinity
        measure()
        (growth, motion) = (demo.growth ?? rounds, demo.motion ?? 0)
        isHeld = demo.growth != nil
    }
}
#endif
