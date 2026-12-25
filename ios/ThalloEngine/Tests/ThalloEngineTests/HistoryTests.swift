import Foundation
import Testing
@testable import ThalloEngine

@Suite struct HistoryTests {
    let limits = Fixtures.design.history, plain = Fixtures.design.defaults
    private func line(_ x: Double) -> [Point] { [Point(x, 0), Point(x, 1)] }
    private func look(_ size: Double) -> Look { var look = plain; look.size = size; return look }
    private func fresh() -> History { var h = History(); h.note([], plain, limits: limits); return h }

    /// A second finger lands just after the first one began a line, so it was a pinch.
    @Test func cancelledDrawing() {
        var h = fresh()
        h.note([line(0)], plain, limits: limits)
        h.startDrawing()
        #expect(h.isDrawing && h.strokes == [line(0)])
        h.cancelDrawing()
        #expect(!h.isDrawing && h.strokes == [line(0)] && h.looks.count == 1 && h.canUndo)
    }

    @Test func undoRedo() {
        var h = fresh()
        h.note([line(0)], plain, limits: limits); h.note([line(0)], look(0.1), limits: limits)
        let isNew = h.note([line(0)], look(0.1), limits: limits)
        #expect(!isNew, "the same thing twice is one step")
        #expect(h.steps.count == 3 && h.canUndo && !h.canRedo)
        var shown = h.move(by: -1)
        #expect(shown == plain && h.strokes == [line(0)] && h.looks.count == 2)
        shown = h.move(by: -1)
        #expect(shown == plain && h.strokes.isEmpty && h.looks.isEmpty && !h.canUndo)
        shown = h.move(by: -1)
        #expect(shown == nil)
        _ = h.move(by: 1); shown = h.move(by: 1)
        #expect(shown == look(0.1) && !h.canRedo)
        _ = h.move(by: -1); h.note([line(0)], look(0.7), limits: limits)
        #expect(!h.canRedo && h.steps.count == 3, "a new step drops the undone ones")
        #expect(h.looks == [plain, look(0.1), look(0.7)], "but the strip still shows every look tried")
    }

    /// While drawing, undo goes line by line. Once it grows, the drawing is one step.
    @Test func linesJoin() {
        var h = fresh()
        h.startDrawing()
        for n in 1 ... 3 { h.note((0 ..< n).map { line(Double($0)) }, plain, limits: limits) }
        #expect(h.isDrawing && h.steps.count == 4 && h.looks.isEmpty)
        _ = h.move(by: -1); #expect(h.strokes.count == 2 && h.isDrawing)
        _ = h.move(by: 1); h.joinLines()
        #expect(!h.isDrawing && h.steps.count == 2 && h.strokes.count == 3 && h.shapes.count == 2)
        _ = h.move(by: -1); #expect(h.strokes.isEmpty)
        var g = fresh()
        g.startDrawing(); g.note([line(0)], plain, limits: limits); _ = g.move(by: -1)
        #expect(!g.isDrawing, "undoing the first line leaves the new drawing")
    }

    @Test func limitsHold() {
        var h = fresh()
        h.startDrawing()
        for n in 0 ..< limits.steps + 40 { h.note([line(0)], look(Double(n) / 1000), limits: limits) }
        #expect(h.steps.count == limits.steps); #expect(h.shapes[h.steps[0].shape]?.looks.count == limits.looks)
        h.joinLines()
        #expect(h.steps.count == 1 && h.at == 0 && h.looks.last == look(Double(limits.steps + 39) / 1000))
    }

    @Test func saves() throws {
        var h = fresh()
        h.isMotionOn = false
        h.note([line(0.1), line(1 / 3)], look(0.3), limits: limits)
        let back = try JSONDecoder().decode(History.self, from: JSONEncoder().encode(h))
        #expect(back.steps == h.steps && back.at == h.at && !back.isMotionOn && back.strokes == h.strokes && back.isSound(Fixtures.design))
        #expect(!History().isSound(Fixtures.design))
        var odd = plain; odd.theme = "gone"
        h.note([line(0)], odd, limits: limits); #expect(!h.isSound(Fixtures.design))
    }
}
