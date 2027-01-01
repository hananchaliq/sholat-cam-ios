import SwiftUI

struct SholatCamLogoView: View {
    let palette: ThemePalette
    var size: CGFloat = 38

    var body: some View {
        Image("AppBrandIcon")
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.25, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [palette.accent10.opacity(0.55), Color.white.opacity(0.16)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: max(0.9, size * 0.025)
                    )
            )
            .shadow(color: palette.accent10.opacity(0.18), radius: size * 0.22, y: size * 0.05)
            .shadow(color: .black.opacity(0.45), radius: size * 0.16, y: size * 0.06)
    }
}
