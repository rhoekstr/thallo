import SwiftUI

extension Path {
    /// Reads the path language of SVG: M, L, H, V, C, A and Z, large or small. Arcs must be parts of circles.
    init(svg text: String) {
        self.init()
        var numbers: [CGFloat] = [], command: Character = "M", at = CGPoint.zero, start = CGPoint.zero
        func run() {
            let isRelative = command.isLowercase, need = ["M": 2, "L": 2, "H": 1, "V": 1, "C": 6, "A": 7, "Z": 0][command.uppercased()] ?? 0
            if need == 0 { closeSubpath(); at = start; return }
            var kind = command.uppercased()
            for i in stride(from: 0, through: numbers.count - need, by: need) {
                let n = Array(numbers[i ..< i + need]), base = isRelative ? at : .zero
                func point(_ j: Int) -> CGPoint { CGPoint(x: base.x + n[j], y: base.y + n[j + 1]) }
                switch kind {
                case "M": at = point(0); start = at; move(to: at); kind = "L" // more pairs after a move are lines
                case "L": at = point(0); addLine(to: at)
                case "H": at.x = base.x + n[0]; addLine(to: at)
                case "V": at.y = base.y + n[0]; addLine(to: at)
                case "C": let to = point(4); addCurve(to: to, control1: point(0), control2: point(2)); at = to
                case "A": let to = point(5); addArc(from: at, to: to, radius: n[0], isLarge: n[3] != 0, isClockwise: n[4] != 0); at = to
                default: break
                }
            }
        }
        var isFirst = true
        for token in text.matches(of: /[A-Za-z]|[-+]?(?:\d+\.?\d*(?:e-?\d+)?|\.\d+)/).map(\.output) {
            if let letter = token.first, letter.isLetter {
                if !isFirst { run() }
                (command, numbers, isFirst) = (letter, [], false)
            } else { numbers.append(CGFloat(Double(token) ?? 0)) }
        }
        if !isFirst { run() }
    }

    private mutating func addArc(from a: CGPoint, to b: CGPoint, radius: CGFloat, isLarge: Bool, isClockwise: Bool) {
        let dx = b.x - a.x, dy = b.y - a.y, d = hypot(dx, dy)
        guard d > 0 else { return }
        let r = max(radius, d / 2), rise = sqrt(max(0, r * r - d * d / 4)) * (isLarge == isClockwise ? -1 : 1)
        let center = CGPoint(x: (a.x + b.x) / 2 - dy / d * rise, y: (a.y + b.y) / 2 + dx / d * rise)
        var turn = atan2(b.y - center.y, b.x - center.x) - atan2(a.y - center.y, a.x - center.x)
        if isClockwise, turn < 0 { turn += 2 * .pi }
        if !isClockwise, turn > 0 { turn -= 2 * .pi }
        addRelativeArc(center: center, radius: r, startAngle: .radians(atan2(a.y - center.y, a.x - center.x)), delta: .radians(turn))
    }
}
