/// A new look for the same drawing. random gives numbers from 0 up to 1, so a test can fix the outcome.
/// Styles, line weights and colors that look best most often are listed more than once.
extension Look {
    public func shuffled(themes: [String], random: () -> Double = { .random(in: 0 ..< 1) }) -> Look {
        func any<T>(_ list: [T]) -> T { list[Int(random() * Double(list.count))] }
        func between(_ a: Double, _ b: Double) -> Double { fixed(a + random() * (b - a), 2) }
        var look = self
        look.style = any([.bloom, .bloom, .kaleido, .shrink, .edges, .disk, .disk, .sunflower, .sunflower, .whirl, .whirl, .branches, .dragon])
        look.copies = [.shrink, .edges, .branches].contains(look.style) ? any([3, 4, 5, 6]) : any([4, 5, 6, 8, 8, 12])
        look.size = switch look.style { case .edges: any([0.4, 0.6, 0.8]); case .branches: between(0.5, 0.8); default: between(0.25, 0.7) }
        look.twist = switch look.style { case .branches: between(0.1, 0.4); case .sunflower, .dragon: any([0, 0, 0, between(0, 1)]); default: any([0, 0.25, 0.5, 0.5, between(0, 1)]) }
        look.theme = any(themes)
        look.rainbow = any([.off, .off, .off, .soft, .full])
        look.ground = any([.dark, .dark, .light])
        look.mix = any([.blend, .blend, .two])
        look.colorBy = any([.copy, .round, .round, .distance, .both])
        look.pen = any([.thin, .mid, .mid, .mid, .bold, .fill])
        return look
    }
}
