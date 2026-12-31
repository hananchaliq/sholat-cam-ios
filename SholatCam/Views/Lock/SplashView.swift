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
            Color.black.ignoresSafeArea()

            Circle()
                .strokeBorder(palette.accent10.opacity(0.28), lineWidth: 1.5)
                .frame(width: 196, height: 196)
                .scaleEffect(haloScale)
                .opacity(haloOpacity)

            Circle()
                .strokeBorder(palette.accent10.opacity(0.14), lineWidth: 1.0)
                .frame(width: 248, height: 248)
                .scaleEffect(haloScale * 1.08)
                .opacity(haloOpacity * 0.7)

            VStack(spacing: 20) {
                SholatCamLogoView(palette: palette, size: 96)
                    .scaleEffect(logoScale)
                    .shadow(color: palette.accent10.opacity(0.22), radius: 24, y: 10)

                VStack(spacing: 5) {
                    HStack(spacing: 0) {
                        Text("Sholat")
                            .foregroundStyle(.white)
                        Text("Cam")
                            .foregroundStyle(palette.accent10)
                    }
                    .font(.system(size: 32, weight: .bold, design: .rounded))

                    Text("SOLAR NOIR · CELESTIAL STUDIO")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .tracking(1.4)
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
