import SwiftUI
import ThalloEngine

/// The whole screen: the art, and a few quiet buttons over it.
struct StudioView: View {
    let studio: Studio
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
    }

    @ViewBuilder private func buttons(_ ink: SwiftUI.Color, _ ground: SwiftUI.Color) -> some View {
        ZStack(alignment: .topLeading) {
            if let menu = studio.menu, let tray = studio.tray(menu) {
                MenuTray(tray: tray, isSide: studio.layout.isSide, isStill: isStill, ink: ink, ground: ground) { button($0, isInMenu: true, ink, ground) }
                    .id(menu)
            }
            ForEach(studio.layout.dock, id: \.control) { button($0, isInMenu: false, ink, ground) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func button(_ placed: Layout.Placed, isInMenu: Bool, _ ink: SwiftUI.Color, _ ground: SwiftUI.Color) -> some View {
        RoundButton(placed: placed, isInMenu: isInMenu, isOn: studio.isOn(placed.control), isEnabled: studio.isEnabled(placed.control), name: studio.name(placed.control), icon: studio.icon(placed.control), ink: ink, ground: ground,
                    show: { isShown in label = isShown ? ButtonLabel(text: studio.name(placed.control), button: placed.frame, isBeside: studio.layout.isSide && !isInMenu) : nil },
                    press: { studio.press(placed.control) })
    }
}

/// An open menu. One outline wraps it and its button together.
private struct MenuTray<Button: View>: View {
    let tray: Layout.Tray, isSide, isStill: Bool, ink, ground: SwiftUI.Color
    @ViewBuilder let button: (Layout.Placed) -> Button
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
    let placed: Layout.Placed, isInMenu, isOn, isEnabled: Bool, name: String, icon: Icon, ink, ground: SwiftUI.Color
    let show: (Bool) -> Void, press: () -> Void
    @State private var isDown = false
    @State private var isHeld = false
    @State private var waiting: Task<Void, Never>?

    private var border: SwiftUI.Color { isOn ? ink : isInMenu ? .clear : ink.opacity(0.24) }
    private var fill: SwiftUI.Color { isInMenu ? (isOn ? ink.opacity(0.14) : .clear) : ground.opacity(isOn ? 0.8 : 0.5) }

    var body: some View {
        let side = placed.frame.width, isTheme = placed.padding == 7, line: CGFloat = isTheme ? 2 : 1.5
        SpinningIcon(isSpinning: placed.control == .motion && isOn, icon: icon, side: side, inset: placed.padding + line, ink: ink, ground: ground)
            .background(Circle().fill(fill))
            .overlay(Circle().strokeBorder(border, lineWidth: line))
            .frame(width: side, height: side)
            .contentShape(.circle)
            .scaleEffect(isDown && isEnabled ? 0.9 : 1)
            .animation(.easeOut(duration: 0.12), value: isDown)
            .opacity(isEnabled ? 1 : 0.3)
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .local).onChanged { _ in begin() }.onEnded { end(at: $0.location) })
            .accessibilityElement()
            .accessibilityLabel(name)
            .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { if isEnabled { press() } }
            .disabled(!isEnabled)
            .offset(x: placed.frame.minX, y: placed.frame.minY)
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
