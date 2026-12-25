import SwiftUI
import ThalloEngine

/// The whole screen: the art, and a few quiet buttons over it.
struct StudioView: View {
    @Bindable var studio: Studio
    @State private var label: ButtonLabel?
    @Environment(\.accessibilityReduceMotion) private var isStill

    var body: some View {
        let palette = studio.design.palette(studio.look), ink = SwiftUI.Color(palette[6]), ground = SwiftUI.Color(palette[0])
        ZStack(alignment: .topLeading) {
            ArtCanvas(studio: studio)
            buttons(ink, ground)
                .opacity(studio.isDrawing ? 0.12 : studio.isGrowing && studio.menu == nil ? 0.3 : 1)
                .animation(isStill ? nil : .easeInOut(duration: 0.35), value: studio.isDrawing)
                .animation(isStill ? nil : .easeInOut(duration: 0.35), value: studio.isGrowing && studio.menu == nil)
                .allowsHitTesting(!studio.isDrawing)
            if let label { LabelBubble(label: label, screen: studio.layout.size, ink: ink, ground: ground) }
        }
        .background(ground)
        .ignoresSafeArea()
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .all)
        .preferredColorScheme(palette[0].brightness > 0.3 ? .light : .dark)
        .sheet(isPresented: $studio.isShowingAbout) { AboutView(ink: ink, ground: ground, accent: SwiftUI.Color(palette[4])) }
    }

    @ViewBuilder private func buttons(_ ink: SwiftUI.Color, _ ground: SwiftUI.Color) -> some View {
        ZStack(alignment: .topLeading) {
            TitleView(frame: studio.layout.title, isSide: studio.layout.isSide, ink: ink, backing: ground.opacity(studio.isSeeingAll ? 0 : 0.6)) { studio.isShowingAbout = true }
            if studio.isAtTiles { TileButtons(studio: studio, ink: ink) { label = $0 } }
            if let menu = studio.menu, let tray = studio.tray(menu) {
                MenuTray(tray: tray, isSide: studio.layout.isSide, isStill: isStill, ink: ink, ground: ground) { button($0, isInMenu: true, ink, ground) } strip: {
                    if let frame = tray.strip { PictureStrip(studio: studio, frame: frame, ink: ink) { label = $0 } }
                }
                    .id(menu)
            }
            ForEach(studio.layout.dock, id: \.control) { button($0, isInMenu: false, ink, ground) }
        }
        .accessibilityAction(.escape) { if studio.menu != nil { studio.closeMenu() } else if studio.isSeeingAll { studio.fly(into: studio.look.style) } }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func button(_ placed: Layout.Placed, isInMenu: Bool, _ ink: SwiftUI.Color, _ ground: SwiftUI.Color) -> some View {
        RoundButton(placed: placed, isInMenu: isInMenu, isOn: studio.isOn(placed.control), isEnabled: studio.isEnabled(placed.control), name: studio.name(placed.control), icon: studio.icon(placed.control), ink: ink, ground: ground, accent: SwiftUI.Color(studio.design.palette(studio.look)[4]),
                    progress: studio.saving?.control == placed.control && placed.control == .saveMovie ? studio.saving?.part : nil, verdict: studio.verdict?.control == placed.control ? studio.verdict : nil,
                    show: { isShown in label = isShown ? ButtonLabel(text: studio.name(placed.control), button: placed.frame, isBeside: studio.layout.isSide && !isInMenu) : nil },
                    press: { studio.press(placed.control) })
    }
}

/// The app's name and the studio's. The studio's opens a page about it, and a line can start on the app's.
private struct TitleView: View {
    let frame: CGRect, isSide: Bool, ink, backing: SwiftUI.Color, open: () -> Void

    var body: some View {
        let layout = isSide ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            Text("Thallo").font(.system(size: 24, weight: .bold)).padding(.horizontal, 12).frame(height: isSide ? 36 : 44).background(backing, in: .capsule)
                .allowsHitTesting(false)
                .accessibilityAddTraits(.isHeader)
            if !isSide { Spacer(minLength: 0).allowsHitTesting(false) }
            Button(action: open) { awryLabs.font(.system(size: 17)).padding(.horizontal, 12).frame(height: 44).background(backing, in: .capsule).contentShape(.capsule) }
                .buttonStyle(.plain)
                .accessibilityLabel("About awryLabs")
        }
        .lineLimit(1).fixedSize(horizontal: isSide, vertical: false)
        .foregroundStyle(ink)
        .frame(width: frame.width, height: frame.height, alignment: isSide ? .topTrailing : .center)
        .offset(x: frame.minX, y: frame.minY)
    }
}

/// An open menu. One outline wraps it and its button together.
private struct MenuTray<Button: View, Strip: View>: View {
    let tray: Layout.Tray, isSide, isStill: Bool, ink, ground: SwiftUI.Color
    @ViewBuilder let button: (Layout.Placed) -> Button
    @ViewBuilder let strip: Strip
    @State private var isShown = false

    var body: some View {
        let outline = Path(svg: tray.outline)
        ZStack(alignment: .topLeading) {
            outline.fill(ground.opacity(0.76))
            outline.stroke(ink.opacity(0.34), lineWidth: 1.5)
            ZStack(alignment: .topLeading) {
                Color.clear.contentShape(.rect).frame(width: tray.frame.width, height: tray.frame.height).offset(x: tray.frame.minX, y: tray.frame.minY).onTapGesture {}
                ForEach(tray.dividers, id: \.minX) { d in ink.opacity(0.22).frame(width: d.width, height: d.height).offset(x: d.minX, y: d.minY) }
                ForEach(tray.buttons, id: \.control) { button($0) }
                strip
            }
            .opacity(isShown ? 1 : 0)
            .offset(x: isShown || !isSide ? 0 : -8, y: isShown || isSide ? 0 : 8)
        }
        .allowsHitTesting(true)
        .onAppear { withAnimation(isStill ? nil : .easeOut(duration: 0.18)) { isShown = true } }
        .accessibilityElement(children: .contain)
    }
}

/// Lifting the finger presses it. Holding for a moment shows its name instead.
private struct RoundButton: View {
    let placed: Layout.Placed, isInMenu, isOn, isEnabled: Bool, name: String, icon: Icon, ink, ground, accent: SwiftUI.Color
    /// How much of a long save is done, and how the last save went.
    let progress: Double?, verdict: Verdict?
    let show: (Bool) -> Void, press: () -> Void
    @State private var isDown = false
    @State private var isHeld = false
    /// A mouse or trackpad rests on it.
    @State private var isOver = false
    @State private var waiting: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var isStill
    private struct Answer { var scale = 1.0, glow = 0.0, shake = 0.0 }

    private var border: SwiftUI.Color { isOn ? ink : isOver && isEnabled ? ink.opacity(isInMenu ? 0.4 : 0.6) : isInMenu ? .clear : ink.opacity(0.24) }
    private var fill: SwiftUI.Color { isInMenu ? (isOn ? ink.opacity(0.14) : .clear) : ground.opacity(isOn ? 0.8 : 0.5) }

    var body: some View {
        let side = placed.frame.width, isTheme = placed.padding == 7, line: CGFloat = isTheme ? 2 : 1.5
        SpinningIcon(isSpinning: placed.control == .motion && isOn, icon: icon, side: side, inset: placed.padding + line, ink: ink, ground: ground)
            .background(Circle().fill(fill))
            .background { if let progress { Sweep(part: progress).fill(accent) } }
            .overlay(Circle().strokeBorder(border, lineWidth: line))
            .frame(width: side, height: side)
            .keyframeAnimator(initialValue: Answer(), trigger: verdict) { [isStill] view, answer in
                view.background(Circle().fill(accent).opacity(answer.glow)).scaleEffect(isStill ? 1 : answer.scale).offset(x: isStill ? 0 : answer.shake)
            } keyframes: { _ in
                let isGood = verdict?.isGood == true, isBad = verdict?.isGood == false
                KeyframeTrack(\.scale) { CubicKeyframe(isGood ? 1.25 : 1, duration: 0.28); CubicKeyframe(1, duration: 0.42) }
                KeyframeTrack(\.glow) { LinearKeyframe(isGood ? 1 : 0, duration: 0.28); LinearKeyframe(0, duration: 0.42) }
                KeyframeTrack(\.shake) { LinearKeyframe(isBad ? -5 : 0, duration: 0.1); LinearKeyframe(isBad ? 5 : 0, duration: 0.2); LinearKeyframe(0, duration: 0.1) }
            }
            .contentShape(.circle)
            .scaleEffect(isDown && isEnabled ? 0.9 : 1)
            .animation(.easeOut(duration: 0.12), value: isDown)
            .opacity(isEnabled ? 1 : 0.3)
            .onHover { hover($0) }
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .local).onChanged { _ in begin() }.onEnded { end(at: $0.location) })
            .accessibilityElement()
            .accessibilityLabel(name)
            .accessibilityValue(progress.map { Text($0, format: .percent.precision(.fractionLength(0))) } ?? Text(verbatim: ""))
            .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { if isEnabled { press() } }
            .disabled(!isEnabled)
            .offset(x: placed.frame.minX, y: placed.frame.minY)
    }

    /// Resting on it for a moment shows its name.
    private func hover(_ isOver: Bool) {
        self.isOver = isOver
        guard !isDown else { return }
        waiting?.cancel()
        if isOver { waiting = Task { try? await Task.sleep(for: .milliseconds(450)); if !Task.isCancelled { show(true) } } } else { show(false) }
    }
    private func begin() {
        guard !isDown else { return }
        isDown = true
        waiting?.cancel()
        show(false)
        waiting = Task { try? await Task.sleep(for: .milliseconds(420)); if !Task.isCancelled { isHeld = true; show(true) } }
    }
    private func end(at p: CGPoint) {
        waiting?.cancel()
        isDown = false
        if isHeld {
            isHeld = false
            waiting = Task { try? await Task.sleep(for: .milliseconds(900)); if !Task.isCancelled { show(false) } }
        } else if CGRect(origin: .zero, size: placed.frame.size).insetBy(dx: -8, dy: -8).contains(p) { press() }
    }
}

/// A slice of a circle, clockwise from the top.
nonisolated private struct Sweep: Shape {
    var part: Double
    func path(in box: CGRect) -> Path {
        let middle = CGPoint(x: box.midX, y: box.midY)
        return Path { $0.move(to: middle); $0.addArc(center: middle, radius: box.width / 2, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * part), clockwise: false); $0.closeSubpath() }
    }
}

/// Every look tried on this drawing, as small pictures in a row that scrolls. A tap goes back to one.
private struct PictureStrip: View {
    let studio: Studio, frame: CGRect, ink: SwiftUI.Color, show: (ButtonLabel?) -> Void

    var body: some View {
        let looks = studio.history.looks
        ScrollViewReader { reader in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: studio.layout.pictureGap) {
                    ForEach(Array(looks.enumerated()), id: \.element) { i, look in
                        PictureButton(studio: studio, look: look, name: "Picture \(i + 1)", isOn: look == studio.look, ink: ink, show: show).id(look)
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Every picture made from this drawing")
            }
            .frame(width: frame.width, height: frame.height)
            .onAppear { reader.scrollTo(studio.look) }
            .onChange(of: studio.look) { reader.scrollTo(studio.look) }
        }
        .offset(x: frame.minX, y: frame.minY)
    }
}

private struct PictureButton: View {
    let studio: Studio, look: Look, name: String, isOn: Bool, ink: SwiftUI.Color, show: (ButtonLabel?) -> Void
    @State private var image: UIImage?
    @State private var place = CGRect.zero
    @Environment(\.displayScale) private var scale

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .circular)
        ZStack { if let image { Image(uiImage: image).resizable() } }
            .frame(width: Layout.picture, height: Layout.picture)
            .clipShape(shape)
            .overlay(shape.strokeBorder(ink.opacity(isOn ? 1 : 0.22), lineWidth: 2))
            .contentShape(shape)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { place = $0 }
            .onTapGesture { studio.pick(look) }
            .onLongPressGesture(minimumDuration: 0.42) {
                show(ButtonLabel(text: name, button: place, isBeside: false))
                Task { try? await Task.sleep(for: .milliseconds(1300)); show(nil) }
            }
            .task(id: look) { image = await studio.thumbnail(look, pixels: Layout.picture * scale) }
            .accessibilityElement()
            .accessibilityLabel(name)
            .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { studio.pick(look) }
    }
}

/// An outline around each tile in the view of every style. A tap flies into it.
private struct TileButtons: View {
    let studio: Studio, ink: SwiftUI.Color, show: (ButtonLabel?) -> Void
    var body: some View {
        let boxes = AllStyles.boxes(studio.layout.size, clear: studio.layout.clear)
        ZStack(alignment: .topLeading) {
            ForEach(Array(zip(studio.design.styles, boxes)), id: \.0) { style, box in TileButton(studio: studio, style: style, box: box, ink: ink, show: show) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Your drawing in every style")
    }
}

private struct TileButton: View {
    let studio: Studio, style: Style, box: CGRect, ink: SwiftUI.Color, show: (ButtonLabel?) -> Void
    @State private var isDown = false
    @State private var isOver = false
    @State private var waiting: Task<Void, Never>?
    @State private var isHeld = false

    var body: some View {
        let isOn = studio.look.style == style, shape = RoundedRectangle(cornerRadius: 14, style: .circular), name = studio.name(.style(style))
        shape.strokeBorder(ink.opacity(isOn || isOver ? 1 : 0.16), lineWidth: isOn ? 2.5 : 1.5)
            .contentShape(shape)
            .frame(width: box.width, height: box.height)
            .scaleEffect(isDown ? 0.97 : 1)
            .onHover { hover($0, name) }
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .local).onChanged { _ in begin(name) }.onEnded { end(at: $0.location) })
            .accessibilityElement()
            .accessibilityLabel(name)
            .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { studio.fly(into: style) }
            .offset(x: box.minX, y: box.minY)
    }

    private func hover(_ isOver: Bool, _ name: String) {
        self.isOver = isOver
        guard !isDown else { return }
        waiting?.cancel()
        if isOver { waiting = Task { try? await Task.sleep(for: .milliseconds(450)); if !Task.isCancelled { show(ButtonLabel(text: name, button: box, isBeside: false)) } } } else { show(nil) }
    }
    private func begin(_ name: String) {
        guard !isDown else { return }
        isDown = true
        waiting?.cancel()
        show(nil)
        waiting = Task { try? await Task.sleep(for: .milliseconds(420)); if !Task.isCancelled { isHeld = true; show(ButtonLabel(text: name, button: box, isBeside: false)) } }
    }
    private func end(at p: CGPoint) {
        waiting?.cancel()
        isDown = false
        if isHeld {
            isHeld = false
            waiting = Task { try? await Task.sleep(for: .milliseconds(900)); if !Task.isCancelled { show(nil) } }
        } else if CGRect(origin: .zero, size: box.size).contains(p) { studio.fly(into: style) }
    }
}

/// The pinwheel turns while motion is on, and stops where it is.
private struct SpinningIcon: View {
    let isSpinning: Bool, icon: Icon, side, inset: CGFloat, ink, ground: SwiftUI.Color
    @State private var angle = 0.0
    @State private var began: Date?
    @Environment(\.accessibilityReduceMotion) private var isStill

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !isSpinning || isStill)) { time in
            IconView(icon: icon, side: side, inset: inset, ink: ink, ground: ground).rotationEffect(.degrees(angle + turned(time.date)))
        }
        .onChange(of: isSpinning, initial: true) { _, isOn in
            if isOn { began = .now } else { angle += turned(.now); began = nil }
        }
    }
    private func turned(_ date: Date) -> Double { began.map { max(0, date.timeIntervalSince($0)) / 7 * 360 } ?? 0 }
}

private struct ButtonLabel: Equatable { let text: String; let button: CGRect; let isBeside: Bool }

private struct LabelBubble: View {
    let label: ButtonLabel, screen: CGSize, ink, ground: SwiftUI.Color
    @State private var size = CGSize.zero
    var body: some View {
        let b = label.button, x = label.isBeside ? b.maxX + 10 : min(max(8, b.midX - size.width / 2), screen.width - size.width - 8), y = label.isBeside ? b.midY - size.height / 2 : max(8, b.minY - size.height - 9)
        Text(label.text).font(.system(size: 14)).foregroundStyle(ground)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(ink, in: .rect(cornerRadius: 14))
            .fixedSize()
            .onGeometryChange(for: CGSize.self, of: \.size) { size = $0 }
            .offset(x: x, y: y)
            .opacity(size == .zero ? 0 : 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
