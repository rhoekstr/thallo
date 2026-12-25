import SwiftUI

@main struct WatchSpeedTestApp: App {
    @State private var test = SpeedTest()
    var body: some Scene { WindowGroup { TestScreen(test: test) } }
}

struct TestScreen: View {
    let test: SpeedTest
    @Environment(\.scenePhase) private var phase
    @Environment(\.isLuminanceReduced) private var isDimmed

    var body: some View {
        ZStack {
            if let job = test.job {
                GeometryReader { screen in
                    Group {
                        switch job.method {
                        case .canvas: CanvasStage(test: test, job: job)
                        case .coreGraphics: BitmapStage(test: test, job: job)
                        case .sprites: SpriteStage(test: test, job: job, size: screen.size)
                        }
                    }
                    .onAppear { test.size = screen.size }
                }
                .id(job.id)
                .ignoresSafeArea()
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(test.report.isEmpty ? "Draws \(SpeedTest.cases.count) pieces three ways, in about three minutes. Keep the screen awake until it ends." : test.report)
                            .font(.system(size: test.report.isEmpty ? 14 : 10, design: test.report.isEmpty ? .default : .monospaced))
                        Button(test.report.isEmpty ? "Start" : "Run again") { test.start() }
                    }
                }
            }
        }
        .persistentSystemOverlays(.hidden)
        // The watch slows drawing down once the wrist drops, which would spoil the numbers.
        .onChange(of: phase == .active && !isDimmed, initial: true) { _, isAwake in test.isAwake = isAwake }
    }
}
