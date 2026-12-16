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
                        let radius: CGFloat = animateBurst ? 22 : 0
                        Circle()
                            .fill(palette.accent10)
                            .frame(width: 4.5, height: 4.5)
                            .offset(x: cos(rad) * radius, y: sin(rad) * radius)
                            .opacity(animateBurst ? 0 : 1)
                    }

                    Circle()
                        .strokeBorder(palette.accent10, lineWidth: 1.8)
                        .frame(width: 34, height: 34)
                        .scaleEffect(animateBurst ? 1.45 : 0.72)
                        .opacity(animateBurst ? 0 : 0.75)
                }

                Circle()
                    .fill(palette.success)
                    .frame(width: 32, height: 32)
                    .overlay(
                        Image(systemName: "checkmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(palette.successForeground)
                    )
                    .scaleEffect(animateBurst || reduceMotion ? 1.0 : 0.65)
            }
            .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(palette.accentSoft)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(palette.accent10.opacity(0.45), lineWidth: 1)
                )
        )
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) {
                animateBurst = true
            }
        }
    }
}
