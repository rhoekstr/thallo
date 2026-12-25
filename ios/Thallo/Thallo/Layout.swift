import CoreGraphics
import ThalloEngine
import UIKit

enum Menu: String, Codable, CaseIterable { case history, colors, style, pen, save }

/// Everything that can be pressed.
enum Control: Hashable {
    case menu(Menu), everyStyle, motion, shuffle
    case rainbow(Rainbow), theme(String), mix(Mix), colorBy(ColorBy), ground
    case style(Style), copies(Int), pen(Pen)
    case undo, redo, reset, savePhoto, saveMovie

    static let dock: [Control] = [.menu(.history), .menu(.colors), .menu(.style), .everyStyle, .menu(.pen), .motion, .shuffle, .menu(.save)]
}

/// Where every button goes. Buttons take the shorter side, where round art leaves room: along the bottom of a tall screen, down the left of a wide one.
/// Sizes match the web app's touch layout.
struct Layout: Equatable {
    struct Placed: Equatable { let control: Control; let frame: CGRect; let padding: CGFloat }
    struct Tray: Equatable {
        let frame: CGRect, buttons: [Placed], dividers: [CGRect], outline: String
        /// Where the row of small pictures goes, in the history menu.
        var strip: CGRect?
    }
    /// The small pictures in the history menu.
    static let picture: CGFloat = 68
    var pictureGap: CGFloat { isSide ? 4 : 6 }


    let size: CGSize, safeArea: UIEdgeInsets, isSide: Bool
    let dock: [Placed]
    /// The size and twist ring moves and shrinks to stay clear of the open menu.
    private(set) var dial = (middle: Point.zero, scale: 1.0)
    private(set) var trays: [Menu: Tray] = [:]

    static func == (a: Layout, b: Layout) -> Bool { a.size == b.size && a.safeArea == b.safeArea }

    init(size: CGSize, safeArea: UIEdgeInsets) {
        (self.size, self.safeArea) = (size, safeArea)
        isSide = size.width > size.height
        // eight always fit: on a phone they move closer together before they get smaller
        let short = min(size.width, size.height), side: CGFloat = short > 470 ? 50 : min(44, (short - 8) / 8), gap: CGFloat = short > 470 ? 6 : max(0, min(6, (short - 368) / 7)), count = CGFloat(Control.dock.count), length = count * side + (count - 1) * gap, isSide = isSide
        let start = ((isSide ? size.height : size.width) - length) / 2, across = isSide ? max(16, safeArea.left) : size.height - max(16, safeArea.bottom) - side
        dock = Control.dock.enumerated().map { i, control in
            let along = start + CGFloat(i) * (side + gap)
            return Placed(control: control, frame: CGRect(x: isSide ? across : along, y: isSide ? along : across, width: side, height: side), padding: side * 0.18)
        }
    }

    /// Where the title goes, across from the buttons: along the top of a tall screen, in the far top corner of a wide one.
    var title: CGRect {
        let top = max(8, safeArea.top), right = max(8, safeArea.right)
        return isSide ? CGRect(x: size.width - right - 116, y: top, width: 116, height: 80) : CGRect(x: 8, y: top, width: size.width - 16, height: 44)
    }
    /// The room the buttons and the title take from each edge.
    var clear: UIEdgeInsets {
        isSide ? UIEdgeInsets(top: 0, left: dock[0].frame.maxX + 14, bottom: 0, right: size.width - title.minX + 6)
            : UIEdgeInsets(top: title.maxY + 6, left: 0, bottom: size.height - dock[0].frame.minY + 14, right: 0)
    }

    // MARK: Menus

    private enum Item { case button(Control), divider, newRow }
    private struct Section { let items: [Item]; var side: CGFloat = 44, gap: CGFloat, maxWidth = CGFloat.infinity, padding: CGFloat = 8, isCentered = false, isAtStart = false
        /// The width of a row of pictures, which takes the place of buttons.
        var strip: CGFloat?
    }

    private func sections(_ menu: Menu, _ design: Design, _ look: Look, _ pictures: Int) -> [Section] {
        let side: CGFloat = isSide ? 44 : 46, gap: CGFloat = isSide ? 4 : 6, isCompact = isSide || size.width < 460 // beside the buttons, or on a phone, menus are narrower
        switch menu {
        case .colors:
            let themes: [Control] = [.rainbow(.soft), .rainbow(.full)] + design.themeOrder.map { .theme($0) }
            let hasLight = design.themes[look.theme]?.light != nil, isNarrow = size.width <= 385
            let mix = Mix.allCases.map { Item.button(.mix($0)) }, by = ColorBy.allCases.map { Item.button(.colorBy($0)) }, ground = hasLight ? [Item.button(.ground)] : []
            return [Section(items: themes.map { .button($0) }, gap: isCompact ? 3 : 4, maxWidth: isCompact ? 234 : 336, padding: 7, isCentered: isCompact),
                    Section(items: mix + [isCompact ? .newRow : .divider] + by + [isCompact && isNarrow ? .newRow : .divider] + ground, gap: 3, maxWidth: isCompact ? 288 : .infinity)]
        case .style:
            return [Section(items: design.styles.isEmpty ? [] : Style.menuOrder.map { .button(.style($0)) }, side: side, gap: gap, maxWidth: isSide ? 236 : 256),
                    Section(items: design.copies.map { .button(.copies($0)) }, side: side, gap: gap)]
        case .pen: return [Section(items: Pen.allCases.map { .button(.pen($0)) }, side: side, gap: gap)]
        case .save: return [Section(items: [.button(.savePhoto), .button(.saveMovie)], side: side, gap: gap)]
        case .history:
            let tools = Section(items: [.button(.undo), .button(.redo), .divider, .button(.reset)], side: side, gap: gap, isAtStart: true), count = CGFloat(pictures)
            let room = isSide ? min(440, size.width - 104 - safeArea.left) : size.width < 700 ? min(326, size.width - 60) : 440
            return pictures == 0 ? [tools] : [tools, Section(items: [], side: Self.picture, gap: pictureGap, strip: min(room, count * Self.picture + (count - 1) * pictureGap))]
        }
    }

    /// Lays out every menu for this look, beside its own button.
    func filled(_ design: Design, _ look: Look, pictures: Int = 0) -> Layout {
        var out = self
        for menu in Menu.allCases {
            let sections = sections(menu, design, look, pictures)
            guard !sections.isEmpty, let button = dock.first(where: { $0.control == .menu(menu) }) else { continue }
            let (tray, dial) = place(sections, beside: button.frame)
            out.trays[menu] = tray
            if menu == .style { out.dial = dial }
        }
        return out
    }

    private func place(_ sections: [Section], beside button: CGRect) -> (Tray, dial: (Point, Double)) {
        let padding: CGFloat = isSide ? 8 : 10, room = size.width - (isSide ? 84 + safeArea.left : 16) - 2 * padding
        struct Row { var items: [(item: Item, x: CGFloat, width: CGFloat)] = []; var width: CGFloat = 0 }
        var rows: [(row: Row, section: Section, y: CGFloat)] = [], y = padding, inner: CGFloat = 0, strip: CGRect?
        for (i, s) in sections.enumerated() {
            var made = [Row()]
            for item in s.items {
                if case .newRow = item { made.append(Row()); continue }
                let width: CGFloat = if case .divider = item { 5.5 } else { s.side }, limit = min(room, s.maxWidth)
                if !made[made.count - 1].items.isEmpty, made[made.count - 1].width + s.gap + width > limit + 0.5 { made.append(Row()) }
                let x = made[made.count - 1].items.isEmpty ? 0 : made[made.count - 1].width + s.gap
                made[made.count - 1].items.append((item, x, width))
                made[made.count - 1].width = x + width
            }
            if i > 0 { y += 8 }
            if let width = s.strip {
                strip = CGRect(x: padding, y: y, width: width, height: s.side)
                inner = max(inner, width)
                y += s.side
                continue
            }
            if made.count > 1, s.items.contains(where: { if case .newRow = $0 { true } else { false } }) { inner = max(inner, min(room, s.maxWidth)) } // as on the web
            for (j, row) in made.enumerated() where !row.items.isEmpty {
                if j > 0 { y += s.items.contains(where: { if case .newRow = $0 { true } else { false } }) ? 2 * s.gap : s.gap }
                rows.append((row, s, y))
                y += s.side
                inner = max(inner, row.width)
            }
        }
        let tray = CGSize(width: inner + 2 * padding, height: y + padding)

        // u runs along the row of buttons and v away from its edge of the screen, so one outline serves both the bottom and the side
        let long = isSide ? size.height : size.width, tu = isSide ? tray.height : tray.width, tv = isSide ? tray.width : tray.height
        let bu = isSide ? button.midY : button.midX, bv = isSide ? button.midX : size.height - button.midY, h = min(button.width / 2 + 6, bu - 1, long - bu - 1), r: CGFloat = 24, f: CGFloat = 11, m: CGFloat = 8
        var x = min(max(m, long - m - tu), max(m, bu - tu / 2))
        // the outline needs room to curve on both sides of the button, or the button right at its end
        if bu - h - x < r + f { x = max(0, bu - h + tu <= long ? bu - h : bu - h - r - f) }
        if x + tu - bu - h < r + f { x = bu + h >= tu ? bu + h - tu : min(long - tu, bu + h + r + f - tu) }
        x = x.rounded()
        let X = x + tu, lo = (bv + button.width / 2 + 18).rounded(), hi = lo + tv, a = bu - h, c = bu + h, meetsStart = a - x < r, meetsEnd = X - c < r
        let frame = CGRect(origin: isSide ? CGPoint(x: lo, y: x) : CGPoint(x: x, y: size.height - hi), size: tray)

        func p(_ u: CGFloat, _ v: CGFloat) -> String { isSide ? "\(v) \(u)" : "\(u) \(size.height - v)" }
        func to(_ u: CGFloat, _ v: CGFloat) -> String { "L" + p(u, v) }
        func arc(_ q: CGFloat, _ u: CGFloat, _ v: CGFloat, _ sweep: Int = 1) -> String { "A\(q) \(q) 0 0 \(sweep) \(p(u, v))" }
        let top = "M" + p(x + r, hi) + to(X - r, hi) + arc(r, X, hi - r)
        let end = meetsEnd ? to(X, bv) : to(X, lo + r) + arc(r, X - r, lo) + to(c + f, lo) + arc(f, c, lo - f, 0) + to(c, bv)
        let start = meetsStart ? to(x, hi - r) : to(a, lo - f) + arc(f, a - f, lo, 0) + to(x + r, lo) + arc(r, x, lo + r) + to(x, hi - r)
        let outline = top + end + arc(h, meetsStart ? x : a, bv) + start + arc(r, x + r, hi) + "Z"

        var buttons: [Placed] = [], dividers: [CGRect] = []
        for (row, section, y) in rows {
            // a section narrower than the tray keeps to its start, as on the web
            let left = frame.minX + padding + (section.isAtStart ? 0 : ((section.isCentered ? inner : min(inner, section.maxWidth)) - row.width) / 2)
            for (item, x, width) in row.items {
                let box = CGRect(x: left + x, y: frame.minY + y, width: width, height: section.side)
                switch item {
                case .button(let control): buttons.append(Placed(control: control, frame: box, padding: section.padding))
                case .divider: dividers.append(CGRect(x: box.minX + 2, y: box.minY + 8, width: 1.5, height: box.height - 16))
                case .newRow: break
                }
            }
        }
        let U = min(size.width, size.height) / 2 * 0.82, far = isSide ? size.width : size.height, scale = min(1, max(0.25, ((far - clear.top - hi) / 2 - 24) / U)), past = max(0, hi + U * scale + 22 - far / 2)
        return (Tray(frame: frame, buttons: buttons, dividers: dividers, outline: outline, strip: strip?.offsetBy(dx: frame.minX, dy: frame.minY)), (isSide ? Point(past, 0) : Point(0, -past), scale))
    }
}

extension Style {
    /// The order the repeat menu shows them in, as on the web.
    static let menuOrder: [Style] = [.bloom, .kaleido, .shrink, .edges, .disk, .sunflower, .whirl, .dragon, .branches]
}
