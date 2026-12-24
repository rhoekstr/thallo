import SwiftUI

@main struct SpeedTestApp: App {
    var body: some Scene { WindowGroup { Screen().ignoresSafeArea().statusBarHidden() } }
}

private struct Screen: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> TestController { TestController() }
    func updateUIViewController(_ controller: TestController, context: Context) {}
}
