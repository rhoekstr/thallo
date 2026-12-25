import ThalloEngine
import UIKit

/// The trackpad, the mouse and the keyboard, for iPad and Mac. They do what they do in the web app.
final class PointerInput: NSObject, UIGestureRecognizerDelegate {
    private let studio: Studio
    private weak var view: UIView?
    private let pinch = UIPinchGestureRecognizer(), scroll = UIPanGestureRecognizer()
    /// The camera when a pinch began.
    private var start: Camera?
    /// A trackpad can go on scrolling right after a pinch, and that should not change the size.
    private var movedAt = 0.0

    init(studio: Studio, view: UIView) {
        (self.studio, self.view) = (studio, view)
        super.init()
        scroll.allowedScrollTypesMask = .all
        pinch.addTarget(self, action: #selector(pinched))
        scroll.addTarget(self, action: #selector(scrolled))
        for g in [pinch, scroll] { g.delegate = self; g.cancelsTouchesInView = false; view.addGestureRecognizer(g) }
    }

    /// Fingers on the screen are the view's own work.
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive event: UIEvent) -> Bool { event.type == (g === pinch ? .transform : .scroll) }

    /// In points from the middle.
    private func spot(_ g: UIGestureRecognizer) -> Point {
        guard let view else { return .zero }
        let p = g.location(in: view)
        return Point(p.x - view.bounds.midX, p.y - view.bounds.midY)
    }

    @objc private func pinched() {
        if pinch.state == .began { start = studio.canTune ? studio.camera : nil }
        guard let start, studio.canTune else { return }
        movedAt = CACurrentMediaTime()
        studio.aim(from: studio.camera, zoom: start.zoom * pinch.scale, at: spot(pinch))
    }

    /// Up close it moves around the piece. Otherwise it changes the size, or the twist with Shift. With Command or Control it is the camera, for a mouse with a wheel.
    @objc private func scrolled() {
        let by = scroll.translation(in: view), now = CACurrentMediaTime()
        scroll.setTranslation(.zero, in: view)
        guard studio.canTune, by != .zero else { return }
        let keys = scroll.modifierFlags, along = by.y != 0 ? by.y : by.x
        if !keys.isDisjoint(with: [.command, .control]) {
            movedAt = now
            studio.aim(from: studio.camera, zoom: studio.camera.zoom * exp(min(30, max(-30, along)) * 0.01), at: spot(scroll))
        } else if !studio.camera.isHome {
            movedAt = now
            studio.aim(from: studio.camera, zoom: studio.camera.zoom, to: Point(by.x, by.y))
        } else if now - movedAt < 0.4 {
            movedAt = now
        } else if !keys.isDisjoint(with: [.shift, .alternate]) {
            studio.tune(size: studio.tuning.size, twist: studio.tuning.twist - along / 2400)
        } else {
            studio.tune(size: studio.tuning.size + along / 2400, twist: studio.tuning.twist)
        }
    }

    // MARK: Keys without Command. The rest are in the menu bar: see Commands.

    static let keys: [String] = ["+", "=", "-", "_", "0", UIKeyCommand.inputEscape, UIKeyCommand.inputUpArrow, UIKeyCommand.inputDownArrow, UIKeyCommand.inputLeftArrow, UIKeyCommand.inputRightArrow]

    /// Plus, minus and 0 are the camera. The arrows are the ring, while it shows. Escape closes a menu, or leaves the view of every style.
    func press(_ key: String) {
        if key == UIKeyCommand.inputEscape {
            if studio.menu != nil { studio.closeMenu() } else if studio.isSeeingAll { studio.fly(into: studio.look.style) }
            return
        }
        guard studio.canTune else { return }
        let (size, twist) = studio.tuning
        switch key {
        case "+", "=": studio.zoom(by: 1.25)
        case "-", "_": studio.zoom(by: 0.8)
        case "0": studio.seeWhole()
        case _ where studio.menu != .style: break
        case UIKeyCommand.inputUpArrow: studio.tune(size: size + 0.04, twist: twist)
        case UIKeyCommand.inputDownArrow: studio.tune(size: size - 0.04, twist: twist)
        case UIKeyCommand.inputRightArrow: studio.tune(size: size, twist: twist + 1 / 36)
        case UIKeyCommand.inputLeftArrow: studio.tune(size: size, twist: twist - 1 / 36)
        default: break
        }
    }
}
