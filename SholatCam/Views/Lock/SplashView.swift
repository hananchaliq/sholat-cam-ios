import SwiftUI

struct SplashView: View {
    let palette: ThemePalette
    let onComplete: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var logoScale: CGFloat = 0.84
    @State private var haloScale: CGFloat = 0.72
    @State private var haloOpacity: Double = 0
    @State private var contentOpacity: Double = 0

    var body: some View {
        ZStack {
            palette.base60.ignoresSafeArea()

            Circle()
                .strokeBorder(palette.accent10.opacity(0.36), lineWidth: 1.4)
                .frame(width: 176, height: 176)
                .scaleEffect(haloScale)
                .opacity(haloOpacity)

            VStack(spacing: 20) {
                SholatCamLogoView(palette: palette, size: 94)
                    .scaleEffect(logoScale)
                    .shadow(color: Color.black.opacity(0.45), radius: 22, y: 12)

                VStack(spacing: 5) {
                    HStack(spacing: 0) {
                        Text("Sholat")
                            .foregroundStyle(palette.textPrimary)
                        Text("Cam")
                            .foregroundStyle(palette.accent10)
                    }
                    .font(.system(size: 32, weight: .bold, design: .rounded))

                    Text("sholat.naan.my.id · Celestial Craft v2.0")
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(palette.textMuted)
                }
                .opacity(contentOpacity)
            }
        }
        .task {
            if reduceMotion {
                logoScale = 1.0
                haloScale = 1.0
                haloOpacity = 0.25
                contentOpacity = 1.0
            } else {
                withAnimation(.spring(response: 0.48, dampingFraction: 0.76)) {
                    logoScale = 1.0
                    contentOpacity = 1.0
                }
                withAnimation(.easeOut(duration: 0.78)) {
                    haloScale = 1.18
                    haloOpacity = 0.34
                }
            }
            try? await Task.sleep(nanoseconds: 880_000_000)
            guard !Task.isCancelled else { return }
            onComplete()
        }
    }
}
