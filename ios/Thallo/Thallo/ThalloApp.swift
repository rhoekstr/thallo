import SwiftUI

@main struct ThalloApp: App {
    @State private var studio = Studio()
    @State private var isOpening = !Studio.isDemo
    var body: some Scene {
        WindowGroup {
            ZStack {
                StudioView(studio: studio).accessibilityHidden(isOpening)
                if isOpening {
                    SplashView {
                        studio.open()
                        withAnimation(.easeInOut(duration: 0.5)) { isOpening = false }
                    }
                    .transition(.opacity)
                }
            }
        }
    }
}
