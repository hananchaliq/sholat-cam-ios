import SwiftUI

struct SplashView: View {
    let palette: ThemePalette
    let onComplete: () -> Void

    @State private var logoScale: CGFloat = 0.86
    @State private var contentOpacity: Double = 0

    var body: some View {
        ZStack {
            palette.base60.ignoresSafeArea()

            VStack(spacing: 18) {
                SholatCamLogoView(palette: palette, size: 86)
                    .scaleEffect(logoScale)

                VStack(spacing: 5) {
                    HStack(spacing: 0) {
                        Text("Sholat")
                            .foregroundStyle(palette.textPrimary)
                        Text("Cam")
                            .foregroundStyle(palette.accent10)
                    }
                    .font(.system(size: 30, weight: .bold, design: .rounded))

                    Text("sholat.naan.my.id · Jurnal Ibadah iOS")
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(palette.textMuted)
                }
                .opacity(contentOpacity)
            }
        }
        .task {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) {
                logoScale = 1.0
                contentOpacity = 1.0
            }
            try? await Task.sleep(nanoseconds: 820_000_000)
            onComplete()
        }
    }
}
