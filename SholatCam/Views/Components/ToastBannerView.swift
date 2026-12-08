import SwiftUI

struct ToastBannerView: View {
    let item: ToastBannerItem
    let palette: ThemePalette
    let onDismiss: () -> Void

    private var iconName: String {
        switch item.kind {
        case .success: return "checkmark.circle.fill"
        case .error: return "exclamationmark.triangle.fill"
        case .info: return "info.circle.fill"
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
            Image(systemName: iconName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(iconColor)

            Text(item.message)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            Button {
                onDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(palette.textMuted)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(palette.fill))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Tutup notifikasi")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().fill(palette.surface30.opacity(palette.isDark ? 0.65 : 0.85)))
                .overlay(Capsule().strokeBorder(iconColor.opacity(0.35), lineWidth: 1))
                .shadow(color: Color.black.opacity(0.25), radius: 14, y: 6)
        )
        .padding(.horizontal, 16)
    }
}
