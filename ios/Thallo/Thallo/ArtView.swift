import SwiftUI
import ThalloEngine

/// The canvas under everything: it shows the art and turns fingers into lines, taps and pinches.
struct ArtCanvas: UIViewRepresentable {
    let studio: Studio
    func makeUIView(context: Context) -> ArtView { ArtView(studio: studio) }
    /// The tiles have names of their own.
    func updateUIView(_ view: ArtView, context: Context) { view.isAccessibilityElement = !studio.isSeeingAll }
}

final class ArtView: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metalLayer: CAMetalLayer { layer as! CAMetalLayer }
    private let studio: Studio
    private var link: CADisplayLink?
    private var smoothing, depth: (any MTLTexture)?
    private var pointer: PointerInput?

    init(studio: Studio) {
        self.studio = studio
        super.init(frame: .zero)
        studio.view = self
        isMultipleTouchEnabled = true
        metalLayer.device = studio.renderer?.device
        metalLayer.pixelFormat = ArtRenderer.pixelFormat
        metalLayer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        metalLayer.isOpaque = true
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.link = link
        studio.ask = { [weak link] in link?.isPaused = false }
        pointer = PointerInput(studio: studio, view: self)
        describe()
    }
    required init?(coder: NSCoder) { fatalError("Not used from a storyboard") }

    override func willMove(toWindow window: UIWindow?) {
        super.willMove(toWindow: window)
        if window == nil { link?.invalidate(); link = nil }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // the window takes keys only once it is the one in front
        NotificationCenter.default.removeObserver(self, name: UIWindow.didBecomeKeyNotification, object: nil)
        guard let window else { return }
        NotificationCenter.default.addObserver(self, selector: #selector(takeKeys), name: UIWindow.didBecomeKeyNotification, object: window)
        takeKeys()
        #if targetEnvironment(macCatalyst)
        // the art fills the window, and the window's own buttons float over it
        guard let scene = window.windowScene else { return }
        scene.titlebar?.titleVisibility = .hidden
        scene.titlebar?.toolbar = nil
        scene.sizeRestrictions?.minimumSize = CGSize(width: 480, height: 560)
        #endif
    }

    // MARK: Keys

    @objc private func takeKeys() { Task { becomeFirstResponder() } }
    override var canBecomeFirstResponder: Bool { true }
    override var keyCommands: [UIKeyCommand]? {
        // an iPad does not pass the zoom keys on to the menu bar, so they work with Command here too
        (PointerInput.keys.map { ($0, ["+", "_"].contains($0) ? .shift : []) } + ["=", "-", "0"].map { ($0, .command) }).map { (key: String, held: UIKeyModifierFlags) in
            let command = UIKeyCommand(input: key, modifierFlags: held, action: #selector(pressKey))
            command.wantsPriorityOverSystemBehavior = true
            return command
        }
    }
    @objc private func pressKey(_ command: UIKeyCommand) { if let key = command.input { pointer?.press(key) } }

    /// VoiceOver's way to say Escape.
    override func accessibilityPerformEscape() -> Bool {
        guard studio.menu != nil || studio.isSeeingAll else { return false }
        pointer?.press(UIKeyCommand.inputEscape)
        return true
    }

    // MARK: The screen

    /// On an iPad the window's own buttons can float over the top left corner, so the title goes below them.
    private var clear: UIEdgeInsets {
        guard traitCollection.userInterfaceIdiom == .pad else { return window?.safeAreaInsets ?? safeAreaInsets }
        return edgeInsets(for: .safeArea(cornerAdaptation: .vertical))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let scale = traitCollection.displayScale, size = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
        guard size.width > 0, size.height > 0 else { return }
        if metalLayer.drawableSize != size || smoothing == nil {
            metalLayer.contentsScale = scale
            metalLayer.drawableSize = size
            func texture(_ format: MTLPixelFormat) -> (any MTLTexture)? {
                let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: Int(size.width), height: Int(size.height), mipmapped: false)
                d.textureType = .type2DMultisample; d.sampleCount = ArtRenderer.samples; d.usage = .renderTarget; d.storageMode = .memoryless
                return studio.renderer?.device.makeTexture(descriptor: d)
            }
            (smoothing, depth) = (texture(ArtRenderer.pixelFormat), texture(ArtRenderer.depthFormat))
        }
        studio.resize(bounds.size, safeArea: clear)
        studio.ask()
    }
    override func safeAreaInsetsDidChange() { super.safeAreaInsetsDidChange(); setNeedsLayout() }

    @objc private func tick(_ link: CADisplayLink) {
        guard bounds.width > 0, let renderer = studio.renderer, let drawable = metalLayer.nextDrawable() else { return }
        link.isPaused = true // unless this frame, or anything until the next, asks for more
        let frame = studio.frame(at: link.targetTimestamp)
        if frame.needsAnother { link.isPaused = false }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = smoothing
        pass.colorAttachments[0].resolveTexture = drawable.texture
        pass.colorAttachments[0].storeAction = .multisampleResolve
        pass.depthAttachment.texture = depth
        pass.stencilAttachment.texture = depth
        switch frame.content {
        case .picture(let picture): renderer.draw(picture, into: pass) { $0.present(drawable) }
        case .sheet(let sheet): renderer.draw(sheet, into: pass) { $0.present(drawable) }
        }
    }

    // MARK: Fingers. One draws, a tap grows it again, two move the camera. The ring opens and closes the petals.

    private var fingers: [UITouch] = []
    private var first: Point?
    /// Where two fingers started, and the camera then.
    private var pinch: (distance: Double, middle: Point, camera: Camera)?
    private var isOnKnob = false, closesMenu = false, isLine = false

    private var unit: Double { min(bounds.width, bounds.height) / 2 }
    /// In points from the middle.
    private func place(_ touch: UITouch) -> Point { let p = touch.preciseLocation(in: self); return Point(p.x - bounds.midX, p.y - bounds.midY) }
    private func pair() -> (distance: Double, middle: Point) { let a = place(fingers[0]), b = place(fingers[1]); return (max(1, (b - a).size), (a + b) * 0.5) }
    private func startPinch() { if studio.canTune { let p = pair(); pinch = (p.distance, p.middle, studio.camera) } }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if studio.isSeeingAll { studio.closeMenu(); return }
        if event?.buttonMask.contains(.secondary) == true { return }
        for touch in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
            // with an Apple Pencil, fingers are only the hand that holds it
            if fingers.first?.type == .pencil { continue }
            if touch.type == .pencil, !fingers.isEmpty { dropFingers() }
            fingers.append(touch)
            studio.hold()
            if fingers.count == 2 {
                if isLine { studio.cancelLine() }
                first = nil
                (isLine, isOnKnob, closesMenu) = (false, false, false)
                startPinch()
            }
            guard fingers.count == 1 else { continue }
            let p = place(touch)
            if let knob = studio.knob, (p - knob).size < 34 { isOnKnob = true; continue }
            closesMenu = studio.menu != nil // a tap elsewhere only closes the menu, a drag closes it and draws, and a pinch leaves it open
            first = p
        }
    }

    private func dropFingers() {
        if isLine { studio.cancelLine() }
        fingers = []
        (first, pinch) = (nil, nil)
        (isLine, isOnKnob, closesMenu) = (false, false, false)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let pinch {
            guard fingers.count == 2 else { return }
            let p = pair()
            studio.aim(from: pinch.camera, zoom: pinch.camera.zoom * p.distance / pinch.distance, at: pinch.middle, to: p.middle)
            return
        }
        guard let touch = fingers.first, touches.contains(touch) else { return }
        if isOnKnob { studio.dragKnob(to: place(touch)); return }
        if let first, (place(touch) - first).size > 7 {
            if closesMenu { studio.closeMenu() }
            studio.startLine(first / unit)
            isLine = true
            self.first = nil
        }
        if isLine { studio.extendLine((event?.coalescedTouches(for: touch) ?? [touch]).map { place($0) / unit }) }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { lift(touches, isTap: true) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { lift(touches, isTap: false) }

    private func lift(_ touches: Set<UITouch>, isTap: Bool) {
        for touch in touches {
            guard let i = fingers.firstIndex(of: touch) else { continue }
            fingers.remove(at: i)
            if pinch != nil { if fingers.isEmpty { pinch = nil } else if fingers.count == 2 { startPinch() }; continue }
            if isLine { studio.endLine() } else {
                let isClosing = closesMenu && first != nil
                if isClosing { studio.closeMenu() }
                if studio.isPausing { if fingers.isEmpty { studio.release() } } else if first != nil, !isClosing, isTap { studio.begin() }
            }
            first = nil
            (isLine, isOnKnob, closesMenu) = (false, false, false)
        }
    }

    // MARK: For VoiceOver

    private func describe() {
        isAccessibilityElement = true
        accessibilityLabel = "Draw anywhere. When you lift your finger, your drawing grows into a pattern."
        accessibilityTraits = [.image, .allowsDirectInteraction]
        /// What the ring does, for people who cannot drag it.
        func action(_ name: String, size: Double = 0, twist: Double = 0) -> UIAccessibilityCustomAction {
            UIAccessibilityCustomAction(name: name) { [studio] _ in
                guard studio.canTune else { return false }
                studio.tune(size: studio.tuning.size + size, twist: studio.tuning.twist + twist)
                return true
            }
        }
        func zoom(_ name: String, by times: Double) -> UIAccessibilityCustomAction {
            UIAccessibilityCustomAction(name: name) { [studio] _ in
                guard studio.canTune else { return false }
                studio.aim(from: studio.camera, zoom: studio.camera.zoom * times)
                return true
            }
        }
        accessibilityCustomActions = [
            UIAccessibilityCustomAction(name: "Grow again") { [studio] _ in guard studio.hasDrawing else { return false }; studio.begin(); return true },
            action("Larger", size: 0.04), action("Smaller", size: -0.04), action("Twist right", twist: 1 / 36), action("Twist left", twist: -1 / 36),
            zoom("Zoom in", by: 1.5), zoom("Zoom out", by: 1 / 1.5),
        ]
    }
}
