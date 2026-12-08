import SwiftUI

struct FloatingTabBar: View {
    @Binding var activeTab: AppTab
    let palette: ThemePalette
    let hasPhoto: Bool
    let batchCount: Int

    @Namespace private var tabNamespace

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppTab.allCases) { tab in
                let isSelected = activeTab == tab
                let showReadyDot = tab == .submit && hasPhoto && !isSelected

                Button {
                    guard activeTab != tab else { return }
                    Haptics.selection()
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.8)) {
                        activeTab = tab
                    }
                } label: {
                    ZStack {
                        if isSelected {
                            Capsule()
                                .fill(palette.accent10)
                                .matchedGeometryEffect(id: "ios-capsule-pill", in: tabNamespace)
                                .shadow(color: palette.accent10.opacity(0.28), radius: 8, y: 3)
                        }

                        VStack(spacing: 3) {
                            ZStack(alignment: .topTrailing) {
                                Image(systemName: tab.systemImage)
                                    .font(.system(size: 17, weight: .semibold))
                                    .symbolRenderingMode(.hierarchical)

                                if tab == .gallery && batchCount > 0 {
                                    Text(batchCount > 99 ? "99+" : "\(batchCount)")
                                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                                        .foregroundStyle(palette.accentForeground)
                                        .padding(.horizontal, 4.5)
                                        .padding(.vertical, 1)
                                        .background(
                                            Capsule().fill(isSelected ? Color.black.opacity(0.28) : palette.accent10)
                                        )
                                        .offset(x: 11, y: -5)
                                } else if showReadyDot {
                                    Circle()
                                        .fill(palette.accent10)
                                        .frame(width: 7, height: 7)
                                        .offset(x: 5, y: -3)
                                }
                            }

                            Text(tab.title)
                                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                .lineLimit(1)
                        }
                        .foregroundStyle(isSelected ? palette.accentForeground : palette.textSecondary)
                        .padding(.vertical, 8)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 52)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(6)
        .background(
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(
                    Capsule()
                        .fill(palette.surface30.opacity(palette.isDark ? 0.55 : 0.72))
                )
                .overlay(
                    Capsule()
                        .strokeBorder(palette.borderStrong, lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(palette.isDark ? 0.45 : 0.14), radius: 22, y: 10)
        )
        .padding(.horizontal, 18)
        .padding(.bottom, 6)
    }
}
