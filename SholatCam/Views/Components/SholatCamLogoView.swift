import SwiftUI

struct SholatCamLogoView: View {
    let palette: ThemePalette
    var size: CGFloat = 38

    var body: some View {
        ZStack {
            // Option B: Emerald Sanctuary Deep Nocturnal Squircle
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                .fill(
                    RadialGradient(
                        colors: [Color(hex: 0x0E3B37), Color(hex: 0x082422), Color(hex: 0x041312)],
                        center: .topLeading,
                        startRadius: size * 0.08,
                        endRadius: size * 1.05
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                        .strokeBorder(Color(hex: 0xE5B964).opacity(0.32), lineWidth: max(1, size * 0.02))
                )

            // Frosted Liquid-Glass Camera Body
            VStack(spacing: -size * 0.045) {
                RoundedRectangle(cornerRadius: size * 0.07, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.32), Color(hex: 0x9BC5BE).opacity(0.14)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: size * 0.28, height: size * 0.11)
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.07, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.45), lineWidth: max(0.75, size * 0.014))
                    )

                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: 0xE6F4F1).opacity(0.30), Color(hex: 0x9BC5BE).opacity(0.14), Color(hex: 0xD9EFEA).opacity(0.24)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: size * 0.68, height: size * 0.44)
                        .overlay(
                            RoundedRectangle(cornerRadius: size * 0.14, style: .continuous)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.62), Color(hex: 0xE5B964).opacity(0.40)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: max(1, size * 0.018)
                                )
                        )

                    // Satin Gold Outer Lens Ring + Obsidian Optical Core
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [Color(hex: 0x1C3534), Color(hex: 0x091314), Color(hex: 0x040809)],
                                center: .topLeading,
                                startRadius: size * 0.02,
                                endRadius: size * 0.24
                            )
                        )
                        .frame(width: size * 0.34, height: size * 0.34)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [Color(hex: 0xF8E3A6), Color(hex: 0xE5B964), Color(hex: 0xB88735)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: max(1.4, size * 0.032)
                                )
                        )

                    // Sculpted Gold Crescent + Optical Glint
                    Image(systemName: "moon.stars.fill")
                        .font(.system(size: size * 0.16, weight: .bold))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color(hex: 0xFCE8AF), Color(hex: 0xE5B964)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                    // Gold Viewfinder Dot
                    Circle()
                        .fill(Color(hex: 0xE5B964))
                        .frame(width: size * 0.07, height: size * 0.07)
                        .offset(x: size * 0.23, y: -size * 0.12)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
