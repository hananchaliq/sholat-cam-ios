import SwiftUI

struct SholatCamLogoView: View {
    let palette: ThemePalette
    var size: CGFloat = 38

    var body: some View {
        Image("AppBrandIcon")
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: max(0.75, size * 0.02))
            )
            .shadow(color: .black.opacity(0.4), radius: size * 0.16, y: size * 0.06)
    }
}
