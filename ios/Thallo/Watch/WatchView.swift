import SpriteKit
import SwiftUI
import ThalloEngine

/// The whole screen is the art, with one tiny button in a corner.
struct WatchView: View {
    let studio: Studio
    @State private var art: ArtPainter
    @State private var label: String?
    @State private var hiding: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var isStill
    @Environment(\.isLuminanceReduced) private var isDimmed

    init(studio: Studio) { self.studio = studio; _art = State(initialValue: ArtPainter(studio: studio)) }

    var body: some View {
        let palette = studio.design.palette(studio.look), ink = SwiftUI.Color(palette[6]), ground = SwiftUI.Color(palette[0])
        GeometryReader { screen in
            let grid = MenuGrid(size: screen.size)
            ZStack(alignment: .topLeading) {
                SpriteView(scene: art.scene, isPaused: !studio.isRunning || isDimmed, preferredFramesPerSecond: 60)
                // the clock is always white, so it gets some shade
                LinearGradient(colors: [palette[0].brightness > 0.3 ? ink.opacity(0.6) : ground.opacity(0.5), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: grid.top * 1.35).allowsHitTesting(false).accessibilityHidden(true)
                if studio.hasMarks, !isDimmed { MarksView(studio: studio, ink: SwiftUI.Color(palette[6] == palette[4] ? palette[5] : palette[6])) }
                if studio.place == .art { Touches(studio: studio) }
                if studio.place != .art {
                    MenuScreen(studio: studio, grid: grid, ink: ink, ground: ground, say: { say($0) }).transition(.opacity)
                }
                CornerButton(place: studio.place, grid: grid, ink: ink, ground: ground) { label = nil; studio.turnCorner() }
                    .opacity(studio.isDrawing ? 0.12 : studio.isGrowing && studio.place == .art ? 0.3 : 1)
                    .animation(isStill ? nil : .easeInOut(duration: 0.35), value: studio.isDrawing)
                    .animation(isStill ? nil : .easeInOut(duration: 0.35), value: studio.isGrowing)
                    .allowsHitTesting(!studio.isDrawing)
                if let label { LabelBubble(text: label, ink: ink, ground: ground).frame(width: screen.size.width).offset(y: grid.top - 6) }
            }
            .animation(isStill ? nil : .easeOut(duration: 0.18), value: studio.place)
            .onChange(of: studio.verdict) { _, verdict in if let verdict, studio.place != .art { say(verdict.words, for: 2.6) } }
            .onChange(of: screen.size, initial: true) { _, size in studio.resize(size) }
        }
        .background(ground)
        .ignoresSafeArea()
    }

    /// Shows a name for a moment.
    private func say(_ name: String, for seconds: Double = 1.3) {
        label = name
        hiding?.cancel()
        hiding = Task { try? await Task.sleep(for: .seconds(seconds)); if !Task.isCancelled { label = nil } }
    }
}

/// A finger draws, a tap grows it again, and the crown comes closer.
private struct Touches: View {
    let studio: Studio
    /// Where the finger came down, until it starts a line.
    @State private var first: Point?
    @State private var isLine = false
    @GestureState private var isDown = false
    @FocusState private var hasCrown: Bool

    var body: some View {
        GeometryReader { screen in
            let middle = Point(screen.size.width / 2, screen.size.height / 2)
            SwiftUI.Color.clear.contentShape(.rect)
                .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .updating($isDown) { _, isDown, _ in isDown = true }
                    .onChanged { move(from: Point($0.startLocation) - middle, to: Point($0.location) - middle) }
                    .onEnded { _ in lift(isTap: true) })
                .onChange(of: isDown) { if !isDown, first != nil || isLine { lift(isTap: false) } } // the system took the finger away
        }
        .focusable()
        .focused($hasCrown)
        .focusEffectDisabled()
        .digitalCrownRotation(Binding { studio.crown } set: { studio.turnCrown(to: $0) }, from: 0, through: studio.farthestTurn, sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: true)
        .onAppear { hasCrown = true }
        .accessibilityElement()
        .accessibilityLabel("Draw anywhere. When you lift your finger, your drawing grows into a pattern.")
        .accessibilityAddTraits(.isImage)
        .accessibilityAction(named: "Grow again") { studio.begin() }
        .accessibilityAction(named: "Zoom in") { studio.turnCrown(to: studio.crown + 0.6) }
        .accessibilityAction(named: "Zoom out") { studio.turnCrown(to: studio.crown - 0.6) }
    }

    private func move(from start: Point, to p: Point) {
        if first == nil, !isLine { first = start; studio.hold() }
        if !isLine, hypot(p.x - start.x, p.y - start.y) > 6 { isLine = true; studio.startLine(start / studio.unit) }
        if isLine { studio.extendLine(p / studio.unit) }
    }
    private func lift(isTap: Bool) {
        if isLine { studio.endLine() } else if studio.isPausing { studio.release() } else if isTap { studio.begin() }
        (first, isLine) = (nil, false)
    }
}

private extension Point { init(_ p: CGPoint) { self.init(Double(p.x), Double(p.y)) } }

/// The ghost finger that shows how, and the ring that fills during the pause.
private struct MarksView: View {
    let studio: Studio, ink: SwiftUI.Color
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { time in
            Canvas { g, size in
                _ = time.date
                let marks = studio.marks()
                g.translateBy(x: size.width / 2, y: size.height / 2)
                func dot(_ p: Point, _ r: Double, _ alpha: Double) { g.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)), with: .color(ink.opacity(alpha))) }
                dot(.zero, 3, 0.5)
                if let last = marks.trail.last {
                    g.stroke(Path { $0.addLines(marks.trail.map { CGPoint($0) }) }, with: .color(ink.opacity(marks.alpha)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [0.5, 7]))
                    dot(last, 11, marks.alpha * 0.6)
                }
                if let part = marks.pause, part > 0 {
                    g.stroke(Path { $0.addArc(center: .zero, radius: 9, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * part), clockwise: false) }, with: .color(ink.opacity(0.6)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct LabelBubble: View {
    let text: String, ink, ground: SwiftUI.Color
    var body: some View {
        Text(text).font(.system(size: 14)).lineLimit(2).multilineTextAlignment(.center).foregroundStyle(ground)
            .padding(.horizontal, 10).padding(.vertical, 5).background(ink, in: .rect(cornerRadius: 13)).padding(.horizontal, 6)
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}
