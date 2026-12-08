import SwiftUI

struct SholatCamLogoView: View {
    let palette: ThemePalette
    var size: CGFloat = 38

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(palette.elevated)
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                        .strokeBorder(palette.borderStrong, lineWidth: 1)
                )

            // Minimalist camera + crescent emblem
            VStack(spacing: -size * 0.04) {
                RoundedRectangle(cornerRadius: size * 0.07, style: .continuous)
                    .fill(palette.textPrimary)
                    .frame(width: size * 0.28, height: size * 0.11)

                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.14, style: .continuous)
                        .fill(palette.textPrimary)
                        .frame(width: size * 0.62, height: size * 0.42)

                    Circle()
                        .fill(palette.base60)
                        .frame(width: size * 0.26, height: size * 0.26)

                    Image(systemName: "moon.fill")
                        .font(.system(size: size * 0.14, weight: .bold))
                        .foregroundStyle(palette.accent10)

                    Circle()
                        .fill(palette.accent10)
                        .frame(width: size * 0.08, height: size * 0.08)
                        .offset(x: size * 0.2, y: -size * 0.11)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
