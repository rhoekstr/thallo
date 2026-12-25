import QuartzCore
import ThalloEngine
import UIKit

/// Everything the app is doing right now: the drawing, its look, its history, how far it has grown and moved, and the open menu.
/// The interface watches the first group. The rest changes every frame, so nothing watches it.
@Observable final class Studio {
    private(set) var look: Look
    private(set) var hasDrawing = false
    private(set) var menu: Menu?
    private(set) var history = History(isMotionOn: !UIAccessibility.isReduceMotionEnabled)
    /// A line is under the finger, so the buttons step aside.
    private(set) var isDrawing = false
    private(set) var isGrowing = false
    private(set) var layout = Layout(size: CGSize(width: 390, height: 844), safeArea: .zero)
    /// The view of every style is open, and its tiles are at rest.
    private(set) var isSeeingAll = false
    private(set) var isAtTiles = false
    /// What is being saved and how much is done, and how the last save went.
    var saving: (control: Control, part: Double)?
    var verdict: Verdict?
    /// The page about awryLabs is open.
    var isShowingAbout = false

    @ObservationIgnored let design: Design
    @ObservationIgnored let starters: Starters
    @ObservationIgnored let engine: Engine
    /// For pictures of other sizes, so the screen's engine keeps what it remembers.
    @ObservationIgnored let pictures: Engine
    @ObservationIgnored let renderer = ArtRenderer()
    @ObservationIgnored weak var view: UIView?
    /// Asks the screen for another frame.
    @ObservationIgnored var ask: () -> Void = {}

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
    @ObservationIgnored private(set) var motion = 0.0
    @ObservationIgnored private var speed = 0.0
    @ObservationIgnored private var lastFrame = 0.0
    @ObservationIgnored private(set) var camera = Camera.home
    /// The camera's way back to the whole piece, while it lasts.
    @ObservationIgnored private var wayBack: (from: Camera, at: Double)?
    /// What a new drawing replaced, until its first line is done.
    @ObservationIgnored private var before: (strokes: [[Point]], growth: Double?, motion: Double, camera: Camera)?
    @ObservationIgnored private var all: AllStyles?
    @ObservationIgnored private var store: Store?
    /// A step waiting for a drag to end.
    @ObservationIgnored private var waiting: Task<Void, Never>?
    @ObservationIgnored private var thumbnails: [Thumbnail: UIImage] = [:]
    @ObservationIgnored private var receiver: Receiver?
    #if targetEnvironment(macCatalyst)
    @ObservationIgnored let exporter = Exporter()
    #endif
    /// Drawings from the watch that have opened.
    @ObservationIgnored private var arrived: Set<UUID> = []
    /// For checks: stay at one moment.
    @ObservationIgnored private var isHeld = false
    @ObservationIgnored private let tap = UIImpactFeedbackGenerator(style: .light)

    private var isStill: Bool { UIAccessibility.isReduceMotionEnabled }
    private var now: Double { CACurrentMediaTime() }
    /// Pixels for each point.
    private var density: Double { Double(view?.traitCollection.displayScale ?? 1) }
    var isPausing: Bool { liftedAt != nil }
    /// Held on one picture for a check, with no splash screen before it.
    static var isDemo: Bool {
        #if DEBUG
        ProcessInfo.processInfo.environment["THALLO_DEMO"] != nil
        #else
        false
        #endif
    }

    init() {
        func shared(_ name: String) -> Data {
            guard let url = Bundle.main.url(forResource: name, withExtension: "json"), let data = try? Data(contentsOf: url) else { fatalError("\(name).json is missing from the app") }
            return data
        }
        do { (design, starters) = (try Design(json: shared("design")), try Starters(json: shared("starters"))) } catch { fatalError("The shared design does not read: \(error)") }
        (engine, pictures) = (Engine(design: design), Engine(design: design))
        look = design.defaults
        #if DEBUG
        if loadDemo() { return }
        #endif
        store = Store()
        if let known = store?.load(), known.isSound(design) { history = known; show() } else { note() }
        receiver = Receiver { [weak self] in await self?.open($0) ?? false }
    }
    /// The splash screen is done, so the drawing grows in.
    func open() { begin(faster: 1.6, isQuiet: true) }

    // MARK: The frame

    enum Content { case picture(Picture), sheet(Sheet) }
    struct Frame { var content: Content; var needsAnother: Bool }

    func frame(at time: Double) -> Frame {
        if all != nil, let sketch { return allFrame(sketch, at: time) }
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
        glide(at: time)
        let scene = makeScene()
        if let scene { rounds = Double(scene.rounds) }
        let isInviting = strokes.isEmpty && line == nil && !isStill
        let picture = Picture(scene: scene, sketch: sketch, ground: design.palette(look)[0], marks: marks(at: time), size: layout.size.vector, pixels: density, camera: camera)
        return Frame(content: .picture(picture), needsAnother: wayBack != nil || pace != nil || liftedAt != nil || (isCalm && (isMotionOn || speed > 0)) || isInviting)
    }

    private func makeScene() -> Scene? {
        guard let sketch else { return nil }
        return engine.scene(sketch, look, growth: growth, motion: motion, zoom: camera.zoom, width: layout.size.width, height: layout.size.height, bendsLines: false)
    }
    private func measure() { if let scene = makeScene() { rounds = Double(scene.rounds) } }
    private func stopGrowing() { pace = nil; if isGrowing { isGrowing = false } }
    private func startOver() { growth = 0; motion = 0; speed = 0 }

    /// Grows from the drawing outward, one round at a time.
    func begin(faster: Double = 1, isQuiet: Bool = false) {
        guard !strokes.isEmpty else { ask(); return }
        note()
        if history.isDrawing { history.joinLines(); store?.save(history) }
        liftedAt = nil
        if all != nil { stopGrowing(); settle(); return }
        startOver()
        goHome()
        measure()
        if isStill { growth = rounds; restedAt = now; stopGrowing() } else {
            let t = design.timing
            pace = min(t.roundMax, max(t.roundMin, t.growth / rounds)) / 1000 / faster
            isGrowing = true
        }
        lastFrame = now
        if !isQuiet { tap.impactOccurred() }
        ask()
    }

    /// Shows a change at once, without growing again.
    private func settle() {
        guard !isHeld else { ask(); return }
        measure()
        all?.stale = 9
        if pace == nil { growth = rounds }
        lastFrame = now
        ask()
    }

    func resize(_ size: CGSize, safeArea: UIEdgeInsets) {
        guard size.width > 0, size.height > 0, layout.size != size || layout.safeArea != safeArea else { return }
        layout = Layout(size: size, safeArea: safeArea)
        aim(from: camera, zoom: camera.zoom)
        all?.last = -1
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
        before = nil
        if liftedAt == nil || !history.isDrawing {
            note()
            before = (strokes, pace == nil ? growth : nil, motion, camera)
            history.startDrawing()
            strokes = []
            goHome(atOnce: true)
        }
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
        before = nil
        dropLine()
        startOver()
        liftedAt = now
        note()
    }
    /// A second finger came down, so the line was half of a pinch. Whatever it had cleared comes back.
    func cancelLine() {
        guard let before else { dropLine(); return }
        self.before = nil
        history.cancelDrawing()
        strokes = before.strokes
        dropLine()
        camera = before.camera
        measure()
        (growth, motion) = (before.growth ?? rounds, before.motion)
    }
    private func dropLine() { line = nil; isDrawing = false; remeasure() }
    private func remeasure() {
        sketch = Sketch(strokes + (line.map { [$0] } ?? []))
        if hasDrawing != !strokes.isEmpty { hasDrawing = !strokes.isEmpty }
        ask()
    }

    // MARK: The camera

    /// From a view, zoom while the piece under one spot goes with it to another. Spots are in points from the middle of the screen.
    func aim(from view: Camera, zoom: Double, at spot: Point = .zero, to end: Point? = nil) {
        wayBack = nil
        camera = view.aimed(zoom: zoom, at: spot, to: end, screen: layout.size, closest: design.camera.closest)
        ask()
    }
    /// Back to the whole piece, gently or at once.
    private func goHome(atOnce: Bool = false) {
        if atOnce || isStill || camera.isHome { (camera, wayBack) = (.home, nil) } else if wayBack == nil { wayBack = (camera, now) }
        ask()
    }
    /// Closer to the middle, or back.
    func zoom(by times: Double) { aim(from: camera, zoom: camera.zoom * times) }
    func seeWhole() { if canTune { goHome() } }
    private func glide(at time: Double) {
        guard let wayBack else { return }
        let left = 1 - min(1, max(0, (time - wayBack.at) / (design.camera.home / 1000)))
        camera = wayBack.from.part(left * left * left)
        if left == 0 { self.wayBack = nil }
    }

    // MARK: Size and twist

    var canTune: Bool { !strokes.isEmpty && liftedAt == nil && line == nil && all == nil }
    var tuning: (size: Double, twist: Double) { (look.size, look.twist) }

    /// Shows a new size and twist at once. A twist past a full turn comes around again.
    func tune(size: Double, twist: Double) {
        look.size = min(1, max(0, size))
        if look.style != .edges { look.twist = twist - twist.rounded(.down) }
        stopGrowing()
        measure()
        growth = rounds
        noteSoon()
        ask()
    }

    /// The ring's handle, in points from the middle of the screen. nil while the ring is hidden.
    var knob: Point? {
        guard menu == .style, !strokes.isEmpty, all == nil else { return nil }
        let dial = layout.filled(design, look).dial, r = unit * (0.22 + 0.6 * look.size) * dial.scale, a = look.twist * 2 * .pi - .pi / 2
        return Point(cos(a) * r, sin(a) * r) + dial.middle
    }
    /// Distance is size, angle is twist.
    func dragKnob(to p: Point) {
        let dial = layout.filled(design, look).dial, d = p - dial.middle
        tune(size: (d.size / unit / dial.scale - 0.22) / 0.6, twist: (atan2(d.y, d.x) + .pi / 2) / (2 * .pi))
    }

    // MARK: Controls

    /// Opens a menu, or closes it if it is the open one.
    func toggle(_ menu: Menu) {
        self.menu = self.menu == menu ? nil : menu
        if self.menu == .history { note() }
        ask()
    }
    func closeMenu() { if menu != nil { menu = nil; ask() } }

    /// Changes how it looks, in place.
    private func restyle(_ change: (inout Look) -> Void) { change(&look); if liftedAt == nil { settle() } else { ask() }; note() }
    /// Changes its shape, and grows it again.
    private func regrow(_ change: (inout Look) -> Void) { change(&look); note(); if liftedAt == nil { begin(faster: design.timing.replayFaster) } }

    func press(_ control: Control) {
        switch control {
        case .menu(let menu): toggle(menu)
        case .everyStyle: closeMenu(); if let all, all.goal == 0 { fly(into: look.style) } else { lookAll() }
        case .motion:
            closeMenu()
            history.isMotionOn.toggle()
            store?.save(history)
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
        case .style(let style): if all != nil { closeMenu(); fly(into: style) } else { regrow { $0.style = style } }
        case .copies(let n): regrow { $0.copies = n }
        case .pen(let pen): restyle { $0.pen = pen }
        case .undo: step(-1)
        case .redo: step(1)
        case .reset: history.isMotionOn = true; regrow { $0 = design.defaults }; store?.save(history)
        case .savePhoto, .saveMovie: save(control)
        }
    }

    // MARK: History

    /// Records how things are now as a step, unless nothing changed.
    private func note() {
        waiting?.cancel()
        if history.note(strokes, look, limits: design.history) { store?.save(history) }
    }
    /// The same, once a drag has stopped for a moment.
    private func noteSoon() {
        waiting?.cancel()
        waiting = Task { try? await Task.sleep(for: .milliseconds(350)); if !Task.isCancelled { note() } }
    }

    private func step(_ d: Int) {
        note()
        let old = (strokes, look.style)
        guard history.move(by: d) != nil else { return }
        stopGrowing()
        show()
        if old != (strokes, look.style) { goHome() }
        if strokes.isEmpty { leaveAll() }
        if history.isDrawing { startOver(); liftedAt = now } else { liftedAt = nil; settle() }
        store?.save(history)
    }
    /// Puts the current step on screen.
    private func show() {
        guard history.steps.indices.contains(history.at) else { return }
        (strokes, look) = (history.strokes, history.steps[history.at].look)
        remeasure()
    }

    /// Opens a drawing from the watch as a step of its own, so undo goes back to what was here. It waits for a drawing under way.
    /// - Returns: whether the drawing was good.
    private func open(_ parcel: Parcel) async -> Bool {
        guard parcel.isSound(design) else { return false }
        guard !arrived.contains(parcel.id) else { return true }
        while line != nil || liftedAt != nil || pace != nil, UIApplication.shared.applicationState == .active { try? await Task.sleep(for: .milliseconds(200)) }
        guard arrived.insert(parcel.id).inserted else { return true }
        note()
        if history.isDrawing { history.joinLines() }
        leaveAll()
        closeMenu()
        stopGrowing()
        goHome(atOnce: true)
        (strokes, look, before) = (parcel.strokes, parcel.look, nil)
        remeasure()
        begin()
        UIAccessibility.post(notification: .announcement, argument: "A drawing from your watch")
        return true
    }

    /// Goes back to a look tried earlier on this drawing.
    func pick(_ look: Look) { if look.style != self.look.style { goHome() }; restyle { $0 = look } }

    private struct Thumbnail: Hashable { let shape: Int, look: Look, side, pixels: Double }
    /// One look on this drawing as a small square, with heavier lines.
    func thumbnail(_ look: Look, pixels: Double) async -> UIImage? {
        guard let sketch, let renderer, history.steps.indices.contains(history.at) else { return nil }
        let side = min(layout.size.width, layout.size.height), key = Thumbnail(shape: history.steps[history.at].shape, look: look, side: side, pixels: pixels)
        if let known = thumbnails[key] { return known }
        let scene = pictures.finished(sketch, look, bolder: 2.4, width: side, height: side, bendsLines: false)
        guard let made = try? await renderer.pixels(of: Picture(scene: scene, sketch: sketch, ground: design.palette(look)[0], size: SIMD2(side, side), pixels: pixels / side)), let image = Self.image(made, width: Int(pixels.rounded())) else { return nil }
        if thumbnails.count > 240 { thumbnails = [:] }
        thumbnails[key] = image
        return image
    }

    // MARK: Every style at once

    /// Pulls back from the style on screen until all nine show.
    private func lookAll() {
        guard hasDrawing else { return }
        if liftedAt != nil || pace != nil { begin() }
        stopGrowing()
        growth = rounds
        wayBack = nil
        if all == nil { all = AllStyles(center: design.styles.firstIndex(of: look.style) ?? 0) } else { all?.goal = 0 }
        (isSeeingAll, lastFrame) = (true, now)
        ask()
    }

    /// Flies into one style.
    func fly(into style: Style) {
        guard all != nil else { return }
        if menu != nil { closeMenu(); return } // the first tap only closes the menu
        all?.center = design.styles.firstIndex(of: style) ?? 0
        all?.goal = 1
        isAtTiles = false
        if style != look.style { camera = .home }
        look.style = style
        lastFrame = now
        note()
        ask()
    }

    private func leaveAll() {
        guard all != nil else { return }
        (all, isSeeingAll, isAtTiles) = (nil, false, false)
        renderer?.forgetTiles()
    }

    private func allFrame(_ sketch: Sketch, at time: Double) -> Frame {
        guard var view = all else { preconditionFailure("The view of every style is not open") }
        let step = min(0.05, max(0, time - lastFrame)), way = view.goal - view.zoom, w = layout.size.width, h = layout.size.height, pixels = density
        lastFrame = time
        if !isHeld {
            speed += min(step * 1.4, max(-step * 1.4, (isMotionOn ? 1 : 0) - speed))
            motion += step * design.timing.roundsPerSecond * speed
        }
        if way != 0 { view.zoom = isStill ? view.goal : way > 0 ? min(1, view.zoom + step / 0.5) : max(0, view.zoom - step / 0.5) }

        let full = AllStyles.boxes(layout.size, clear: layout.clear), seen = view.seen(full, width: w), palette = design.palette(look), e = view.eased
        if view.zoom == 0 { camera = .home }
        let near = camera.part(e)
        func scene(_ i: Int, bolder: Double, zoom: Double = 1) -> Scene {
            var look = look
            look.style = design.styles[i]
            return engine.finished(sketch, look, motion: motion, bolder: bolder, zoom: zoom, width: w, height: h, bendsLines: false)
        }
        // while things move, a few tiles a frame keep up; while the camera flies, one
        let turns = view.last < 0 ? 9 : speed > 0 ? (way != 0 ? 1 : 3) : min(3, view.stale)
        let fresh = (0 ..< turns).map { _ in view.last = (view.last + 1) % 9; return (place: view.last, scene: scene(view.last, bolder: 2)) }
        view.stale = max(0, view.stale - turns)
        var chosen: (place: Int, scene: Scene, camera: Camera)?
        if e > 0 {
            let scene = scene(view.center, bolder: 2 - e, zoom: near.zoom)
            chosen = (view.center, scene, near)
            rounds = Double(scene.rounds); growth = rounds
        }
        all = view
        let sheet = Sheet(fresh: fresh, chosen: chosen, boxes: seen.boxes, corner: seen.corner, tilePixels: full[0].width / w * pixels, sketch: sketch, ground: palette[0].mixed(with: palette[1], 1 - e), tileGround: palette[0], size: SIMD2(w, h), pixels: pixels)
        if view.zoom == 1, view.goal == 1 { leaveAll(); restedAt = -.infinity } else if isAtTiles != (view.zoom == 0 && view.goal == 0) { isAtTiles.toggle() }
        return Frame(content: .sheet(sheet), needsAnother: isMotionOn || speed > 0 || view.stale > 0 || view.zoom != view.goal || all == nil)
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
            let middle = layout.filled(design, look).dial.middle, d = knob - middle, r = d.size, a = atan2(d.y, d.x)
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
extension CGSize {
    nonisolated var vector: SIMD2<Double> { SIMD2(Double(width), Double(height)) }
}

#if DEBUG
extension Studio {
    /// For checks: THALLO_DEMO names a file with a drawing, a look, a menu, and a moment to hold still at.
    /// camera is its zoom, x and y. looks fills the history first. zoom opens the view of every style, from 0 for all the tiles to 1 for the whole screen.
    private struct Demo: Decodable { let strokes: [[Point]]; let look: Look; var menu: Menu?; var growth, motion, zoom: Double?; var isMoving: Bool?; var looks: [Look]?; var camera: [Double]? }

    private func loadDemo() -> Bool {
        guard let path = ProcessInfo.processInfo.environment["THALLO_DEMO"], let data = FileManager.default.contents(atPath: path), let demo = try? JSONDecoder().decode(Demo.self, from: data) else { return false }
        (strokes, look, menu, history.isMotionOn) = (demo.strokes, demo.look, demo.menu, demo.isMoving ?? false)
        for look in (demo.looks ?? []) + [look] { history.note(strokes, look, limits: design.history) }
        sketch = Sketch(strokes)
        hasDrawing = !strokes.isEmpty
        restedAt = -.infinity
        measure()
        (growth, motion) = (demo.growth ?? rounds, demo.motion ?? 0)
        isHeld = demo.growth != nil
        if let c = demo.camera, c.count == 3 { camera = Camera(zoom: c[0], x: c[1], y: c[2]) }
        if let zoom = demo.zoom {
            all = AllStyles(zoom: zoom, goal: isHeld ? zoom : 0, center: design.styles.firstIndex(of: look.style) ?? 0)
            isSeeingAll = true
        }
        return true
    }
}
#endif
