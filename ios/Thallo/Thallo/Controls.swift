import ThalloEngine

extension Studio: Choices {
    func tray(_ menu: Menu) -> Layout.Tray? { layout.filled(design, look, pictures: menu == .history ? history.looks.count : 0).trays[menu] }
}
