import SwiftUI

@main struct ThalloWatchApp: App {
    @State private var studio = Studio()
    var body: some Scene { WindowGroup { WatchView(studio: studio) } }
}
