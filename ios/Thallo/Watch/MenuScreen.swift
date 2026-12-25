import SwiftUI
import ThalloEngine

/// Three columns, whose bottom left place belongs to the corner button. The base menu's eight buttons fill the rest.
struct MenuGrid {
    let size: CGSize
    /// Buttons are at least 44 points apart and wide enough to touch.
    var side: CGFloat { min(52, (size.width - 24) / 3 - 2) }
    /// From the screen's edge to the middle of the outer buttons, clear of its round corners.
    private var edge: CGFloat { side / 2 + 7 }
    var column: CGFloat { (size.width - 2 * edge) / 2 }
    var row: CGFloat { min(column, (size.height - top - side - 7) / 2) }
    /// Below the clock.
    var top: CGFloat { max(28, size.height * 0.145) }
    var corner: CGPoint { CGPoint(x: edge, y: size.height - edge) }
    func place(_ i: Int) -> CGPoint { CGPoint(x: edge + CGFloat(i % 3) * column, y: size.height - edge - CGFloat(2 - i / 3) * row) }
    /// What the corner button takes from the bottom.
    var foot: CGFloat { edge + side / 2 + 2 }
}

/// Looks tiny over the art and the tiles, and is easy to hit. It opens the menu, goes back a step, or closes it.
struct CornerButton: View {
    let place: Studio.Place, grid: MenuGrid, ink, ground: SwiftUI.Color, press: () -> Void

    var body: some View {
        let isTiny = place == .art || place == .everyStyle, shown: CGFloat = isTiny ? 22 : grid.side - 8, (name, icon): (String, Icon) = switch place { case .art: ("Menu", .more); case .menu: ("Back", .back); case .base, .everyStyle: ("Close", .close) }
        IconView(icon: icon, side: shown, inset: place == .art ? 4 : shown * 0.27, ink: ink, ground: ground)
            .background(ground.opacity(isTiny ? 0.5 : 0.9), in: .circle)
            .overlay(Circle().strokeBorder(ink.opacity(isTiny ? 0.4 : 0.3), lineWidth: 1))
            .frame(width: grid.side, height: grid.side)
            .contentShape(.rect)
            .onTapGesture(perform: press)
            .accessibilityElement()
            .accessibilityLabel(name)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { press() }
            .position(isTiny ? CGPoint(x: grid.corner.x - 7, y: grid.corner.y + 7) : grid.corner)
    }
}

/// The base menu, one of its menus in its place, or the drawing in every style.
struct MenuScreen: View {
    let studio: Studio, grid: MenuGrid, ink, ground: SwiftUI.Color, say: (String) -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            ground.opacity(studio.isSeeingAll ? 1 : 0.7).contentShape(.rect).onTapGesture { studio.close() }.accessibilityHidden(true)
            switch studio.place {
            case .art: EmptyView()
            case .base: ForEach(Array(Control.dock.enumerated()), id: \.element) { i, control in button(control).position(grid.place(i < 6 ? i : i + 1)) }
            case .menu(let menu): sections(menu).id(menu)
            case .everyStyle: TileGrid(studio: studio, grid: grid, ink: ink, say: say)
            }
        }
    }

    private func sections(_ menu: Menu) -> some View {
        let columns = Array(repeating: GridItem(.fixed(grid.side), spacing: grid.column - grid.side), count: 3)
        return ScrollView {
            VStack(spacing: 8) {
                ForEach(Array(studio.sections(menu).enumerated()), id: \.offset) { i, controls in
                    if i > 0 { ink.opacity(0.22).frame(width: grid.column, height: 1.5) }
                    LazyVGrid(columns: columns, spacing: max(2, grid.row - grid.side)) {
                        ForEach(controls.prefix(i == 0 ? 6 : 0), id: \.self) { button($0) }
                        if i == 0, controls.count > 6 { SwiftUI.Color.clear } // the corner button's place, so it covers nothing at first
                        ForEach(controls.dropFirst(i == 0 ? 6 : 0), id: \.self) { button($0) }
                    }
                }
                if menu == .history, !studio.history.looks.isEmpty {
                    ink.opacity(0.22).frame(width: grid.column, height: 1.5)
                    PictureGrid(studio: studio, grid: grid, columns: columns, ink: ink, say: say)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, grid.place(0).y - grid.side / 2)
            .padding(.bottom, grid.foot)
            .contentShape(.rect)
            .onTapGesture { studio.close() }
        }
        .scrollIndicators(.hidden)
        .mask { LinearGradient(stops: [.init(color: .clear, location: 0.6 * grid.top / grid.size.height), .init(color: .black, location: 1.05 * grid.top / grid.size.height)], startPoint: .top, endPoint: .bottom) } // clear of the clock
    }

    private func button(_ control: Control) -> some View {
        MenuButton(name: studio.name(control), icon: studio.icon(control), isOn: studio.isOn(control), isEnabled: control == .menu(.save) ? studio.hasDrawing : studio.isEnabled(control), isTheme: control.isTheme, isSpinning: control == .motion && studio.isMotionOn,
                   isWaiting: control == .menu(.save) && studio.isSending, verdict: control == .menu(.save) ? studio.verdict : nil, side: grid.side, ink: ink, ground: ground, press: { studio.press(control) }, say: say)
    }
}

private extension Control {
    var isTheme: Bool { switch self { case .theme, .rainbow: true; default: false } }
}

private extension Studio {
    /// What each menu holds, in groups.
    func sections(_ menu: Menu) -> [[Control]] {
        switch menu {
        case .history: [[.undo, .redo, .reset]]
        case .colors: [[.rainbow(.soft), .rainbow(.full)] + design.themeOrder.map { .theme($0) }, Mix.allCases.map { .mix($0) }, ColorBy.allCases.map { .colorBy($0) } + (design.themes[look.theme]?.light != nil ? [.ground] : [])]
        case .style: [Style.menuOrder.map { .style($0) }, design.copies.map { .copies($0) }]
        case .pen: [Pen.allCases.map { .pen($0) }]
        case .save: []
        }
    }
}

private struct MenuButton: View {
    let name: String, icon: Icon, isOn, isEnabled, isTheme, isSpinning, isWaiting: Bool, verdict: Studio.Verdict?, side: CGFloat, ink, ground: SwiftUI.Color, press: () -> Void, say: (String) -> Void
    @Environment(\.accessibilityReduceMotion) private var isStill
    /// The button glows when a drawing was sent and shakes when it was not, as saving does on the iPhone.
    private struct Answer { var scale = 1.0, glow = 0.0, shake = 0.0 }

    var body: some View {
        HoldButton(press: press, hold: { say(name) }) {
            TimelineView(.animation(minimumInterval: 1 / 30, paused: !isSpinning || isStill)) { time in
                IconView(icon: icon, side: side, inset: side * (isTheme ? 0.18 : 0.23), ink: ink, ground: ground)
                    .rotationEffect(.degrees(isSpinning && !isStill ? (time.date.timeIntervalSinceReferenceDate / 7).truncatingRemainder(dividingBy: 1) * 360 : 0))
            }
            .background(ink.opacity(isOn ? 0.16 : 0), in: .circle)
            .overlay(Circle().strokeBorder(ink.opacity(isOn ? 1 : 0), lineWidth: 1.5))
            .contentShape(.circle)
        }
        .keyframeAnimator(initialValue: Answer(), trigger: verdict) { [isStill, ink] view, answer in
            view.background(Circle().fill(ink).opacity(answer.glow)).scaleEffect(isStill ? 1 : answer.scale).offset(x: isStill ? 0 : answer.shake)
        } keyframes: { _ in
            let isGood = verdict?.isGood == true, isBad = verdict?.isGood == false
            KeyframeTrack(\.scale) { CubicKeyframe(isGood ? 1.2 : 1, duration: 0.28); CubicKeyframe(1, duration: 0.42) }
            KeyframeTrack(\.glow) { LinearKeyframe(isGood ? 0.6 : 0, duration: 0.28); LinearKeyframe(0, duration: 0.42) }
            KeyframeTrack(\.shake) { LinearKeyframe(isBad ? -5 : 0, duration: 0.1); LinearKeyframe(isBad ? 5 : 0, duration: 0.2); LinearKeyframe(0, duration: 0.1) }
        }
        .opacity(!isEnabled ? 0.3 : isWaiting ? 0.55 : 1)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .disabled(!isEnabled)
    }
}

/// A button that shows its name when held, and then does not press.
private struct HoldButton<Label: View>: View {
    let press, hold: () -> Void
    @ViewBuilder let label: Label
    /// The touch now ending was a hold.
    @State private var wasHeld = false
    @State private var wait: Task<Void, Never>?
    var body: some View {
        Button { if !wasHeld { press() } } label: { label }
            .buttonStyle(Shrinking { isDown in
                wait?.cancel()
                guard isDown else { return }
                wasHeld = false
                wait = Task { try? await Task.sleep(for: .milliseconds(420)); if !Task.isCancelled { wasHeld = true; hold() } }
            })
    }
    private struct Shrinking: ButtonStyle {
        let changed: (Bool) -> Void
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.scaleEffect(configuration.isPressed ? 0.9 : 1).animation(.easeOut(duration: 0.12), value: configuration.isPressed)
                .onChange(of: configuration.isPressed) { changed(configuration.isPressed) }
        }
    }
}

/// Every look tried on this drawing, oldest first. A tap goes back to one.
private struct PictureGrid: View {
    let studio: Studio, grid: MenuGrid, columns: [GridItem], ink: SwiftUI.Color, say: (String) -> Void
    var body: some View {
        let screen = min(grid.size.width, grid.size.height), side = grid.side
        let looks = Array(studio.history.looks.enumerated())
        func still(_ i: Int, _ look: Look) -> some View {
            Still(studio: studio, look: look, screen: CGSize(width: screen, height: screen), size: CGSize(width: side, height: side), bolder: 2.4, name: "Picture \(i + 1)", isOn: look == studio.look, ink: ink, say: say) { studio.pick(look) }
        }
        return LazyVGrid(columns: columns, spacing: 6) {
            ForEach(looks.prefix(3), id: \.element) { still($0, $1) }
            if looks.count > 3 { SwiftUI.Color.clear } // the corner button's place
            ForEach(looks.dropFirst(3), id: \.element) { still($0, $1) }
        }
    }
}

/// The drawing in all nine styles, as still pictures in the screen's own proportions. A tap opens one.
private struct TileGrid: View {
    let studio: Studio, grid: MenuGrid, ink: SwiftUI.Color, say: (String) -> Void
    var body: some View {
        let gap: CGFloat = 4, room = CGSize(width: grid.size.width - 12, height: grid.size.height - grid.top - 34)
        let height = min((room.height - 2 * gap) / 3, (room.width - 2 * gap) / 3 * grid.size.height / grid.size.width), tile = CGSize(width: height * grid.size.width / grid.size.height, height: height)
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(tile.width), spacing: gap), count: 3), spacing: gap) {
            ForEach(studio.design.styles, id: \.self) { style in
                let look = { var look = studio.look; look.style = style; return look }()
                Still(studio: studio, look: look, screen: grid.size, size: tile, bolder: 2, name: studio.name(.style(style)), isOn: style == studio.look.style, ink: ink, say: say) { studio.open(style) }
            }
        }
        .frame(width: grid.size.width)
        .offset(y: grid.top)
    }
}

private struct Still: View {
    /// What the picture shows, so undo to another drawing makes it again.
    private struct Subject: Equatable { let look: Look, strokes: [[Point]] }
    let studio: Studio, look: Look, screen, size: CGSize, bolder: Double, name: String, isOn: Bool, ink: SwiftUI.Color, say: (String) -> Void, press: () -> Void
    @State private var image: CGImage?
    @Environment(\.displayScale) private var scale

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 9)
        HoldButton(press: press, hold: { say(name) }) {
            ZStack { if let image { Image(decorative: image, scale: scale).resizable() } }
                .frame(width: size.width, height: size.height)
                .clipShape(shape)
                .overlay(shape.strokeBorder(ink.opacity(isOn ? 1 : 0.2), lineWidth: isOn ? 2 : 1))
                .contentShape(shape)
        }
            .task(id: Subject(look: look, strokes: studio.history.strokes)) { if let sketch = studio.sketch { image = await studio.pictures.picture(sketch, look, screen: screen, pixels: size.width * scale, bolder: bolder) } }
            .accessibilityLabel(name)
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

extension Icon {
    static let more = Icon([Layer(path: Path { p in for x in [4.0, 12, 20] { p.addEllipse(in: CGRect(x: x - 2.6, y: 9.4, width: 5.2, height: 5.2)) } }, line: nil, fill: .ink)])
    static let back = Icon("M15.500 4.500 8 12l7.500 7.500", line: 2.4)
    static let close = Icon("M5 5 19 19M19 5 5 19", line: 2.4)
}
