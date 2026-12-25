import ThalloEngine

enum Menu: String, Codable, CaseIterable { case history, colors, style, pen, save }

/// Everything that can be pressed.
enum Control: Hashable {
    case menu(Menu), everyStyle, motion, shuffle
    case rainbow(Rainbow), theme(String), mix(Mix), colorBy(ColorBy), ground
    case style(Style), copies(Int), pen(Pen)
    case undo, redo, reset, savePhoto, saveMovie

    static let dock: [Control] = [.menu(.history), .menu(.colors), .menu(.style), .everyStyle, .menu(.pen), .motion, .shuffle, .menu(.save)]
}

extension Style {
    /// The order the repeat menu shows them in, as on the web.
    static let menuOrder: [Style] = [.bloom, .kaleido, .shrink, .edges, .disk, .sunflower, .whirl, .dragon, .branches]
}
