import Foundation
import ThalloEngine
import WatchKit

/// Everything the watch app is doing right now. It keeps the iPhone app's timing and rules, without its camera, ring and saving.
/// The interface watches the first group. The rest changes every frame, so nothing watches it.
@Observable final class Studio: Choices {
    /// What covers the art.
    enum Place: Equatable { case art, base, menu(Menu), everyStyle }

    private(set) var look: Look
    private(set) var hasDrawing = false
    private(set) var place = Place.art
    private(set) var history = History(isMotionOn: !WKAccessibilityIsReduceMotionEnabled())
    /// A line is under the finger, so the button steps aside.
    private(set) var isDrawing = false
    private(set) var isGrowing = false
    /// The hint before the first line, or the ring that fills during the pause.
    private(set) var hasMarks = false
    /// Something is changing, so the screen keeps drawing. Otherwise it rests, to save the battery.
    private(set) var isRunning = true

    var menu: Menu? { if case .menu(let menu) = place { menu } else { nil } }
    var isSeeingAll: Bool { place == .everyStyle }

    @ObservationIgnored let design: Design
    @ObservationIgnored let pictures: PictureMaker
    @ObservationIgnored private let starters: Starters
    @ObservationIgnored private let engine: Engine
    @ObservationIgnored private(set) var size = CGSize.zero

    @ObservationIgnored private var strokes: [[Point]] = []
    @ObservationIgnored private var line: [Point]?
    /// The measured drawing, with the line under the finger.
    @ObservationIgnored private(set) var sketch: Sketch?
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
    /// Frames in a row that had nothing new to show.
    @ObservationIgnored private var idle = 0
    @ObservationIgnored private var store: Store?
    /// For checks: stay at one moment.
    @ObservationIgnored private var isHeld = false

    /// Busy styles draw this part of the iPhone's most copies. Raise or lower it once the speed test has run on a real watch.
    static let detail = 0.5
    private var isStill: Bool { WKAccessibilityIsReduceMotionEnabled() }
    var now: Double { ProcessInfo.processInfo.systemUptime }
    var isPausing: Bool { liftedAt != nil }

    init() {
        func shared(_ name: String) -> Data {
            guard let url = Bundle.main.url(forResource: name, withExtension: "json"), let data = try? Data(contentsOf: url) else { fatalError("\(name).json is missing from the app") }
            return data
        }
        do { (design, starters) = (try Design(json: shared("design")), try Starters(json: shared("starters"))) } catch { fatalError("The shared design does not read: \(error)") }
        engine = Engine(design: design, detail: Self.detail)
        pictures = PictureMaker(design: design, detail: Self.detail)
        look = design.defaults
        #if DEBUG
        if loadDemo() { return }
        #endif
        store = Store()
        if let known = store?.load(), known.isSound(design) { history = known; show() } else { note() }
        remark()
    }

    // MARK: The frame

    struct Frame {
        let scene: Scene, sketch: Sketch
        /// Nothing has grown yet, so the drawing is all there is.
        let isOnlySketch: Bool
        /// Nothing about the shape will change until a new drawing or look.
        let isGrown: Bool
    }

    /// nil when nothing is drawn.
    func frame() -> Frame? {
        let time = now, timing = design.timing, step = min(0.05, max(0, time - lastFrame))
        lastFrame = time
        if let lifted = liftedAt, line == nil, time - lifted >= timing.pause / 1000 { begin() }
        if let pace {
            growth += step / (growth < 1 ? pace * timing.firstRoundSlower : pace)
            if growth >= rounds { growth = rounds; restedAt = time; stopGrowing() }
        }
        let isCalm = !isHeld && !strokes.isEmpty && pace == nil && liftedAt == nil && line == nil
        if isCalm {
            let goal = history.isMotionOn && time - restedAt > timing.rest / 1000 ? 1.0 : 0
            speed += min(step * 0.7, max(-step * 1.4, goal - speed))
            motion += step * timing.roundsPerSecond * speed
        }
        let isBusy = pace != nil || liftedAt != nil || line != nil || (isCalm && (history.isMotionOn || speed > 0))
        idle = isBusy ? 0 : idle + 1
        if idle == 4 { Task { if idle >= 4 { isRunning = false } } } // a few frames late, so the last change is surely on screen
        guard let sketch, let scene = makeScene() else { return nil }
        rounds = Double(scene.rounds)
        return Frame(scene: scene, sketch: sketch, isOnlySketch: growth == 0 && motion == 0, isGrown: growth >= rounds)
    }

    /// Asks the screen for another frame.
    private func ask() { idle = 0; if !isRunning { isRunning = true } }
    private func makeScene() -> Scene? {
        guard let sketch, size.width > 0 else { return nil }
        return engine.scene(sketch, look, growth: growth, motion: motion, width: size.width, height: size.height, bendsLines: false)
    }
    private func measure() { if let scene = makeScene() { rounds = Double(scene.rounds) } }
    private func stopGrowing() { pace = nil; if isGrowing { isGrowing = false } }
    private func startOver() { growth = 0; motion = 0; speed = 0 }
    private func remark() {
        let has = strokes.isEmpty || line != nil || liftedAt != nil
        if hasMarks != has { hasMarks = has }
    }

    /// Grows from the drawing outward, one round at a time.
    func begin(faster: Double = 1, isQuiet: Bool = false) {
        guard !strokes.isEmpty else { ask(); return }
        note()
        if history.isDrawing { history.joinLines(); store?.save(history) }
        liftedAt = nil
        startOver()
        measure()
        if isStill { growth = rounds; restedAt = now; stopGrowing() } else {
            let t = design.timing
            pace = min(t.roundMax, max(t.roundMin, t.growth / max(1, rounds))) / 1000 / faster
            isGrowing = true
        }
        lastFrame = now
        if !isQuiet { WKInterfaceDevice.current().play(.click) }
        remark()
        ask()
    }

    /// Shows a change at once, without growing again.
    private func settle() {
        guard !isHeld else { ask(); return }
        measure()
        if pace == nil { growth = rounds }
        ask()
    }

    func resize(_ size: CGSize) {
        guard size.width > 0, size != self.size else { return }
        let isFirst = self.size == .zero
        self.size = size
        if isFirst, !isHeld, !strokes.isEmpty { begin(faster: 1.6, isQuiet: true) } else if liftedAt == nil, pace == nil { settle() }
    }

    // MARK: Drawing

    /// Half the shorter side of the screen is 1 in the drawing's units.
    var unit: Double { max(1, min(size.width, size.height) / 2) }

    /// Holds the pause while a finger is down.
    func hold() { if liftedAt != nil { liftedAt = .infinity } }
    /// The finger left without drawing.
    func release() { if liftedAt != nil { liftedAt = now; ask() } }

    /// A new line after growth has started begins a new drawing. Within the pause it adds to this one.
    func startLine(_ p: Point) {
        if liftedAt == nil || !history.isDrawing {
            note()
            history.startDrawing()
            strokes = []
        }
        stopGrowing()
        startOver()
        line = [p]
        isDrawing = true
        remeasure()
    }
    func extendLine(_ p: Point) {
        guard let last = line?.last, hypot(p.x - last.x, p.y - last.y) * unit > 1.5 else { return }
        line?.append(p)
        remeasure()
    }
    func endLine() {
        guard let line else { return }
        strokes.append(line)
        self.line = nil
        isDrawing = false
        startOver()
        liftedAt = now
        remeasure()
        note()
    }
    private func remeasure() {
        sketch = Sketch(strokes + (line.map { [$0] } ?? []))
        if hasDrawing != !strokes.isEmpty { hasDrawing = !strokes.isEmpty }
        remark()
        ask()
    }

    // MARK: Controls

    /// The corner button opens the base menu, goes back a step, or closes it.
    func turnCorner() {
        switch place {
        case .art: place = .base
        case .menu: place = .base
        case .base, .everyStyle: place = .art
        }
    }
    func close() { if place != .art { place = .art } }

    /// Changes how it looks, in place.
    private func restyle(_ change: (inout Look) -> Void) { change(&look); if liftedAt == nil { settle() } else { ask() }; note() }
    /// Changes its shape, and grows it again.
    private func regrow(_ change: (inout Look) -> Void) { change(&look); note(); if liftedAt == nil { begin(faster: design.timing.replayFaster) } }

    func press(_ control: Control) {
        switch control {
        case .menu(let menu): place = .menu(menu); if menu == .history { note() }
        case .everyStyle: if hasDrawing { place = .everyStyle }
        case .motion:
            close()
            history.isMotionOn.toggle()
            store?.save(history)
            if history.isMotionOn { restedAt = -.infinity }
            ask()
        case .shuffle:
            close()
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
        case .undo: step(-1)
        case .redo: step(1)
        case .reset: history.isMotionOn = true; regrow { $0 = design.defaults }; store?.save(history)
        case .savePhoto, .saveMovie: break // not decided yet: see section 15 of the PRD
        }
    }

    /// Opens one style from the view of every style.
    func open(_ style: Style) {
        close()
        guard style != look.style else { return }
        restyle { $0.style = style }
        restedAt = -.infinity
    }

    // MARK: History

    /// Records how things are now as a step, unless nothing changed.
    private func note() { if history.note(strokes, look, limits: design.history) { store?.save(history) } }

    private func step(_ d: Int) {
        note()
        guard history.move(by: d) != nil else { return }
        stopGrowing()
        show()
        if history.isDrawing { startOver(); liftedAt = now } else { liftedAt = nil; settle() }
        remark()
        store?.save(history)
    }
    /// Puts the current step on screen.
    private func show() {
        guard history.steps.indices.contains(history.at) else { return }
        (strokes, look) = (history.strokes, history.steps[history.at].look)
        remeasure()
    }
    /// Goes back to a look tried earlier on this drawing.
    func pick(_ look: Look) { restyle { $0 = look } }

    // MARK: Quiet marks

    struct Marks {
        /// Dots of the hint's trail, and the finger at its end.
        var trail: [Point] = [], alpha = 0.0
        /// How much of the pause is over.
        var pause: Double?
    }
    func marks() -> Marks {
        if strokes.isEmpty, line == nil {
            let c = isStill ? 0.8 : (now / (design.timing.hint / 1000)).truncatingRemainder(dividingBy: 1), last = max(1, Int(min(1, c / 0.6) * Double(starters.hint.count - 1)))
            return Marks(trail: starters.hint.prefix(last + 1).map { $0 * unit }, alpha: isStill ? 0.4 : 0.42 * min(1, max(0, (1 - c) / 0.2)))
        }
        return Marks(pause: line == nil ? liftedAt.map { min(1, max(0, (now - $0) / (design.timing.pause / 1000))) } : nil)
    }
}

#if DEBUG
extension Studio {
    /// For checks: THALLO_DEMO holds a drawing, a look, what is open, and a moment to hold still at.
    private struct Demo: Decodable { var strokes: [[Point]]?; var starter: Int?; let look: Look; var open: String?; var growth, motion: Double?; var isMoving: Bool?; var looks: [Look]? }

    private func loadDemo() -> Bool {
        guard let text = ProcessInfo.processInfo.environment["THALLO_DEMO"], let demo = try? JSONDecoder().decode(Demo.self, from: Data(text.utf8)) else { return false }
        (strokes, look, history.isMotionOn) = (demo.strokes ?? demo.starter.map { starters.starters[$0] } ?? [], demo.look, demo.isMoving ?? false)
        for look in (demo.looks ?? []) + [look] { history.note(strokes, look, limits: design.history) }
        sketch = Sketch(strokes)
        hasDrawing = !strokes.isEmpty
        isHeld = demo.growth != nil
        (growth, motion) = (demo.growth ?? 0, demo.motion ?? 0)
        switch demo.open { case "base": place = .base; case "everyStyle": place = .everyStyle; case let name?: place = Menu(rawValue: name).map { .menu($0) } ?? .art; case nil: break }
        remark()
        return true
    }
}
#endif
