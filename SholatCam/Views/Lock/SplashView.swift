import SwiftUI

struct SplashView: View {
    let palette: ThemePalette
    let onComplete: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var logoScale: CGFloat = 0.72
    @State private var logoOpacity: Double = 0
    @State private var ringScale: CGFloat = 0.65
    @State private var ringOpacity: Double = 0
    @State private var reticleRotation: Double = -28
    @State private var textOffset: CGFloat = 14
    @State private var textOpacity: Double = 0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            // Warm Solar Gold studio backlight
            RadialGradient(
                colors: [
                    palette.accent10.opacity(ringOpacity * 0.24),
                    palette.accent10.opacity(ringOpacity * 0.05),
                    Color.clear
                ],
                center: .center,
                startRadius: 12,
                endRadius: 210
            )
            .ignoresSafeArea()

            // Rotating precision viewfinder aperture rings
            ZStack {
                Circle()
                    .stroke(
                        palette.accent10.opacity(0.32),
                        style: StrokeStyle(lineWidth: 1.4, dash: [18, 12])
                    )
                    .frame(width: 184, height: 184)
                    .rotationEffect(.degrees(reticleRotation))
                    .scaleEffect(ringScale)
                    .opacity(ringOpacity)

                Circle()
                    .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.9)
                    .frame(width: 236, height: 236)
                    .scaleEffect(ringScale * 1.06)
                    .opacity(ringOpacity * 0.7)
            }

            VStack(spacing: 22) {
                SholatCamLogoView(palette: palette, size: 102)
                    .scaleEffect(logoScale)
                    .opacity(logoOpacity)
                    .shadow(color: palette.accent10.opacity(0.28), radius: 28, y: 12)

                VStack(spacing: 8) {
                    HStack(spacing: 0) {
                        Text("Sholat")
                            .foregroundStyle(.white)
                        Text("Cam")
                            .foregroundStyle(palette.accent10)
                    }
                    .font(.system(size: 34, weight: .bold, design: .rounded))

                    HStack(spacing: 6) {
                        Circle()
                            .fill(palette.success)
                            .frame(width: 6, height: 6)
                        Text("NOIR STUDIO · JURNAL IBADAH")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(1.5)
                            .foregroundStyle(Color.white.opacity(0.68))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(Color.white.opacity(0.06))
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8))
                    )
                }
                .offset(y: textOffset)
                .opacity(textOpacity)
            }
        }
        .task {
            if reduceMotion {
                logoScale = 1.0
                logoOpacity = 1.0
                ringScale = 1.0
                ringOpacity = 0.65
                reticleRotation = 0
                textOffset = 0
                textOpacity = 1.0
            } else {
                withAnimation(LivingMotion.bouncy) {
                    logoScale = 1.0
                    logoOpacity = 1.0
                }
                withAnimation(.easeOut(duration: 0.75)) {
                    ringScale = 1.08
                    ringOpacity = 0.85
                    reticleRotation = 16
                }
                withAnimation(LivingMotion.reveal.delay(0.14)) {
                    textOffset = 0
                    textOpacity = 1.0
                }
            }
            try? await Task.sleep(nanoseconds: 860_000_000)
            guard !Task.isCancelled else { return }
            onComplete()
        }
    }
}
