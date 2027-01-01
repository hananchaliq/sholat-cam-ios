import SwiftUI

struct ToastBannerView: View {
    let item: ToastBannerItem
    let palette: ThemePalette
    let onDismiss: () -> Void

    private var iconName: String {
        switch item.kind {
        case .success: return "checkmark.circle.fill"
        case .error: return "exclamationmark.triangle.fill"
        case .info: return "sparkles"
        }
    }

    private var iconColor: Color {
        switch item.kind {
        case .success: return palette.success
        case .error: return palette.danger
        case .info: return palette.accent10
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(iconColor.opacity(0.18))
                    .frame(width: 30, height: 30)
                Image(systemName: iconName)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(iconColor)
            }

            Text(item.message)
                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            Spacer(minLength: 4)

            Button {
                Haptics.light()
                onDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(palette.textMuted)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(palette.fill))
            }
            .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.88))
            .accessibilityLabel("Tutup notifikasi")
        }
        .padding(.leading, 10)
        .padding(.trailing, 10)
        .padding(.vertical, 8)
        .background(
            ZStack {
                NoirGlassBackdropView(isDark: palette.isDark, style: palette.isDark ? .systemThinMaterialDark : .systemThinMaterialLight)
                Capsule()
                    .fill(palette.surface30.opacity(palette.isDark ? 0.80 : 0.90))
            }
            .clipShape(Capsule())
        )
        .overlay(
            Capsule()
                .strokeBorder(
                    LinearGradient(
                        colors: [iconColor.opacity(0.55), Color.white.opacity(0.12)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
        )
        .shadow(color: Color.black.opacity(0.45), radius: 18, y: 8)
        .padding(.horizontal, 16)
    }
}
