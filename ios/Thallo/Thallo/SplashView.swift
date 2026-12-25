import SwiftUI

/// The app's opening, laid out like the ones in the studio's other apps. The system's own launch screen before it is the same plain color, so nothing flashes. A tap skips it.
struct SplashView: View {
    let done: () -> Void
    @State private var isShown = false
    @State private var isBreathing = false
    @State private var isDone = false
    @Environment(\.accessibilityReduceMotion) private var isStill
    /// The icon's own colors, whatever theme the drawing behind has.
    private static let ground = SwiftUI.Color("Launch"), ink = SwiftUI.Color(red: 212 / 255, green: 219 / 255, blue: 232 / 255)

    var body: some View {
        ZStack {
            Self.ground
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                VStack(spacing: 14) {
                    Image("Splash").resizable().frame(width: 168, height: 168).scaleEffect(isBreathing ? 1.04 : 1)
                    Text("Thallo").font(.system(size: 44, weight: .bold))
                    Text("Draw a line. Watch it bloom.").font(.system(size: 16)).opacity(0.75)
                }
                Spacer(minLength: 0)
                VStack(spacing: 8) {
                    Text("by \(awryLabs)").font(.system(size: 17))
                    Text("awrylabs.com").font(.system(size: 13)).opacity(0.75)
                }
            }
            .padding(24)
            .safeAreaPadding()
            .opacity(isShown ? 1 : 0)
            .offset(y: isShown || isStill ? 0 : 10)
        }
        .foregroundStyle(Self.ink)
        .ignoresSafeArea()
        .contentShape(.rect)
        .onTapGesture(perform: finish)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Thallo. Draw a line. Watch it bloom. By awryLabs.")
        .accessibilityAddTraits(.isImage)
        .task {
            withAnimation(isStill ? nil : .easeOut(duration: 0.6)) { isShown = true }
            if !isStill { withAnimation(.easeInOut(duration: 2)) { isBreathing = true } }
            try? await Task.sleep(for: .seconds(isStill ? 1 : 2))
            finish()
        }
    }

    private func finish() {
        guard !isDone else { return }
        isDone = true
        done()
    }
}
