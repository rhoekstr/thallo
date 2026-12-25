import ThalloEngine

/// What the buttons need to know. The iPhone and the watch each have a studio that answers.
protocol Choices {
    var design: Design { get }
    var look: Look { get }
    var history: History { get }
    /// The open menu.
    var menu: Menu? { get }
    var hasDrawing: Bool { get }
    var isSeeingAll: Bool { get }
}

/// What each button is called, how it looks, and whether it is on.
extension Choices {
    var isMotionOn: Bool { history.isMotionOn }

    func name(_ control: Control) -> String {
        switch control {
        case .menu(.history): "History"
        case .menu(.colors): "Colors"
        case .menu(.style): "Repeat style"
        case .menu(.pen): "Line style"
        #if os(watchOS)
        case .menu(.save): "Send to iPhone"
        #else
        case .menu(.save): "Save"
        #endif
        case .everyStyle: "See every style"
        case .motion: "Motion"
        case .shuffle: "Shuffle"
        case .rainbow(let r): r == .full ? "True rainbow" : "Soft rainbow"
        case .theme(let key): design.themes[key]?.name ?? key
        case .mix(let mix): design.names.mix[mix] ?? mix.rawValue
        case .colorBy(let by): design.names.by[by] ?? by.rawValue
        case .ground: "Light or dark"
        case .style(let style): design.names.styles[style] ?? style.rawValue
        case .copies(let n): "\(n) copies"
        case .pen(let pen): design.names.pens[pen] ?? pen.rawValue
        case .undo: "Undo"
        case .redo: "Redo"
        case .reset: "Reset options"
        case .savePhoto: "Save photo"
        case .saveMovie: "Save video"
        }
    }

    func icon(_ control: Control) -> Icon {
        let isLight = design.palette(look)[0].brightness > 0.3
        func side(_ key: String) -> [RGB] { let t = design.themes[key]; return (isLight ? t?.light : nil) ?? t?.dark ?? design.palette(look) }
        return switch control {
        case .menu(.history): .history
        case .menu(.colors): .current(design.stops(look), isRainbow: look.rainbow != .off)
        case .menu(.style): Icon.styles[look.style] ?? .motion
        case .menu(.pen): Icon.pens[look.pen] ?? .motion
        case .menu(.save): .save
        case .everyStyle: .everyStyle
        case .motion: .motion
        case .shuffle: .shuffle
        case .rainbow(let r): r == .full ? .rainbow(isLight ? design.spectrum.light : design.spectrum.dark) : .trio(["rose", "amber", "blue"].map { side($0)[4] })
        case .theme(let key): .trio([2, 4, 5].map { side(key)[$0] }, ground: side(key)[0])
        case .mix(let mix): Icon.mix[mix] ?? .motion
        case .colorBy(let by): Icon.colorBy[by] ?? .motion
        case .ground: isLight ? .moon : .sun
        case .style(let style): Icon.styles[style] ?? .motion
        case .copies(let n): .copies(n)
        case .pen(let pen): Icon.pens[pen] ?? .motion
        case .undo: .undo
        case .redo: .redo
        case .reset: .reset
        case .savePhoto: .photo
        case .saveMovie: .movie
        }
    }

    func isOn(_ control: Control) -> Bool {
        switch control {
        case .menu(let menu): self.menu == menu
        case .everyStyle: isSeeingAll
        case .shuffle, .ground, .undo, .redo, .reset, .savePhoto, .saveMovie: false
        case .motion: isMotionOn
        case .rainbow(let r): look.rainbow == r
        case .theme(let key): look.rainbow == .off && look.theme == key
        case .mix(let mix): look.mix == mix
        case .colorBy(let by): look.colorBy == by
        case .style(let style): look.style == style
        case .copies(let n): look.copies == n
        case .pen(let pen): look.pen == pen
        }
    }

    func isEnabled(_ control: Control) -> Bool {
        switch control {
        case .everyStyle: hasDrawing
        case .undo: history.canUndo
        case .redo: history.canRedo
        case .reset: !isMotionOn || look != design.defaults
        case .saveMovie: !isSeeingAll
        default: true
        }
    }
}
