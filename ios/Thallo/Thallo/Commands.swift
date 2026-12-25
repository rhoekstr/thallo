import SwiftUI
import ThalloEngine
import UIKit

/// The menu bar on a Mac, and on an iPad with a keyboard. It only repeats what the buttons and gestures do.
struct StudioCommands: Commands {
    let studio: Studio

    var body: some Commands {
        CommandGroup(replacing: .appInfo) { Button("About Thallo") { studio.isShowingAbout = true } }
        CommandGroup(replacing: .newItem) {}
        CommandGroup(replacing: .saveItem) {
            Button("Save Photo…") { studio.press(.savePhoto) }.keyboardShortcut("s").disabled(!studio.hasDrawing)
            // the Save menu shows how far along the video is
            Button("Save Video…") { if studio.menu != .save { studio.press(.menu(.save)) }; studio.press(.saveMovie) }.keyboardShortcut("s", modifiers: [.command, .shift]).disabled(!studio.hasDrawing || studio.isSeeingAll)
        }
        CommandGroup(replacing: .undoRedo) {
            Button("Undo") { studio.press(.undo) }.keyboardShortcut("z").disabled(!studio.history.canUndo)
            Button("Redo") { studio.press(.redo) }.keyboardShortcut("z", modifiers: [.command, .shift]).disabled(!studio.history.canRedo)
        }
        CommandMenu("Art") {
            Button("Grow Again") { studio.begin() }.keyboardShortcut(.return).disabled(!studio.hasDrawing || studio.isSeeingAll)
            Button("See Every Style") { studio.press(.everyStyle) }.keyboardShortcut("e").disabled(!studio.hasDrawing)
            Button("Shuffle") { studio.press(.shuffle) }.keyboardShortcut("r")
            Toggle("Motion", isOn: Binding { studio.isMotionOn } set: { _ in studio.press(.motion) }).keyboardShortcut("m", modifiers: [.command, .shift])
            Button("Reset Options") { studio.press(.reset) }.disabled(!studio.isEnabled(.reset))
        }
        CommandGroup(replacing: .toolbar) {
            Button("Zoom In") { if studio.canTune { studio.zoom(by: 1.25) } }.keyboardShortcut("+").disabled(!studio.hasDrawing || studio.isSeeingAll)
            Button("Zoom Out") { if studio.canTune { studio.zoom(by: 0.8) } }.keyboardShortcut("-").disabled(!studio.hasDrawing || studio.isSeeingAll)
            Button("Whole Picture") { studio.seeWhole() }.keyboardShortcut("0").disabled(!studio.hasDrawing || studio.isSeeingAll)
        }
    }
}

/// Takes out the menu items the system adds for documents and text, since there are none.
final class MenuCleaner: UIResponder, UIApplicationDelegate {
    override func buildMenu(with builder: any UIMenuBuilder) {
        super.buildMenu(with: builder)
        guard builder.system == .main else { return }
        for menu in [UIMenu.Identifier.document, .standardEdit, .autoFill, .help, .find, .spelling, .substitutions, .transformations, .speech] { builder.remove(menu: menu) }
    }
}
