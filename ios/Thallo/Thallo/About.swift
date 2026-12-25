import SwiftUI

/// The studio's name, set in type as in its other apps.
let awryLabs = Text("\(Text("awry").italic().fontWeight(.light))\(Text("Labs").fontWeight(.bold))")

/// Who made this, what happens to your drawings, and how to write to us. Opens from awryLabs in the title.
struct AboutView: View {
    let ink, ground, accent: SwiftUI.Color
    @State private var height: CGFloat = 340
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var textSize

    private static let site = URL(string: "https://awrylabs.com/")!, privacy = URL(string: "https://awrylabs.com/thallo/privacy/")!, mail = URL(string: "mailto:coffee@awrylabs.com")!
    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    Link(destination: Self.site) {
                        HStack(spacing: 10) {
                            IconView(icon: .awryLabs, side: 44, inset: 0, ink: ink, ground: ground)
                            awryLabs.font(.largeTitle).lineLimit(1).minimumScaleFactor(0.5)
                        }
                    }
                    .accessibilityLabel("awryLabs")
                    .accessibilityHint("Opens awrylabs.com")
                    Spacer()
                    Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 17, weight: .semibold)).frame(width: 44, height: 44).background(ink.opacity(0.12), in: .circle) }
                        .accessibilityLabel("Close")
                }
                Text("Thallo collects nothing about you. Your drawings stay on your own devices and are never sent to us or anyone else. No account, no ads, no tracking.")
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 0) {
                    row("awrylabs.com", "globe", Self.site, hint: "Opens the website")
                    ink.opacity(0.16).frame(height: 1)
                    row("Privacy policy", "hand.raised", Self.privacy, hint: "Opens awrylabs.com")
                    ink.opacity(0.16).frame(height: 1)
                    row("coffee@awrylabs.com", "envelope", Self.mail, hint: "Starts an email")
                }
                .background(ink.opacity(0.08), in: .rect(cornerRadius: 16))
                Text("Thallo \(version)").font(.footnote).opacity(0.7)
            }
            .padding(24)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(ink)
        .tint(ink)
        .buttonStyle(.plain) // a Mac would put a gray box behind each link
        .presentationDetents([.height(height)])
        .presentationBackground(ground)
    }

    private func row(_ name: String, _ symbol: String, _ link: URL, hint: String) -> some View {
        Link(destination: link) {
            HStack(spacing: 12) {
                if !textSize.isAccessibilitySize { Image(systemName: symbol).foregroundStyle(accent).frame(width: 26) }
                // shrinks to fit, because breaking the address would add hyphens that are not in it
                Text(name).lineLimit(1).minimumScaleFactor(0.3)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right").font(.footnote.weight(.semibold)).opacity(0.6)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
            .contentShape(.rect)
        }
        .accessibilityLabel(name)
        .accessibilityHint(hint)
    }
}
