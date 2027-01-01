import SwiftUI

struct CelebrationBurstView: View {
    let palette: ThemePalette
    let title: String
    var subtitle: String = "Tersimpan otomatis di Google Docs & progres istiqomah diperbarui"

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animateBurst = false

    private let sparkAngles: [Double] = [0, 45, 90, 135, 180, 225, 270, 315]

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                if !reduceMotion {
                    ForEach(Array(sparkAngles.enumerated()), id: \.offset) { _, deg in
                        let rad = deg * .pi / 180.0
                        let radius: CGFloat = animateBurst ? 24 : 0
                        Circle()
                            .fill(palette.accent10)
                            .frame(width: 4.5, height: 4.5)
                            .offset(x: cos(rad) * radius, y: sin(rad) * radius)
                            .opacity(animateBurst ? 0 : 1)
                    }

                    Circle()
                        .strokeBorder(palette.accent10, lineWidth: 1.8)
                        .frame(width: 36, height: 36)
                        .scaleEffect(animateBurst ? 1.52 : 0.70)
                        .opacity(animateBurst ? 0 : 0.80)
                }

                Circle()
                    .fill(palette.success)
                    .frame(width: 34, height: 34)
                    .overlay(
                        Image(systemName: "checkmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(palette.successForeground)
                    )
                    .shadow(color: palette.success.opacity(0.45), radius: 8)
                    .scaleEffect(animateBurst || reduceMotion ? 1.0 : 0.62)
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .noirGlassCard(palette: palette, cornerRadius: 20, tintAccent: true, elevated: true)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(LivingMotion.bouncy) {
                animateBurst = true
            }
        }
    }
}
