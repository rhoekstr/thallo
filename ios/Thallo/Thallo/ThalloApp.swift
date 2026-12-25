import SwiftUI

@main struct ThalloApp: App {
    @State private var studio = Studio()
    var body: some Scene { WindowGroup { StudioView(studio: studio) } }
}
