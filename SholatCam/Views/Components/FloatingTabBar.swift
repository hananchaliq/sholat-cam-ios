import SwiftUI

struct FloatingTabBar: View {
    @Binding var activeTab: AppTab
    let palette: ThemePalette
    let hasPhoto: Bool
    let batchCount: Int

    @Namespace private var tabNamespace

    var body: some View {
        let isDarkBar = activeTab == .camera || palette.isDark

        HStack(spacing: 2) {
            ForEach(AppTab.allCases) { tab in
                let isSelected = activeTab == tab
                let showReadyDot = tab == .submit && hasPhoto && !isSelected

                Button {
                    guard activeTab != tab else { return }
                    Haptics.selection()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        activeTab = tab
                    }
                } label: {
                    VStack(spacing: 3) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: tab.systemImage)
                                .font(.system(size: 18, weight: isSelected ? .semibold : .medium))
                                .symbolRenderingMode(.hierarchical)

                            if tab == .gallery && batchCount > 0 {
                                Text(batchCount > 99 ? "99+" : "\(batchCount)")
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 4.5)
                                    .padding(.vertical, 1)
                                    .background(Capsule().fill(palette.accent10))
                                    .offset(x: 11, y: -5)
                            } else if showReadyDot {
                                Circle()
                                    .fill(palette.accent10)
                                    .frame(width: 7, height: 7)
                                    .offset(x: 5, y: -3)
                            }
                        }

                        Text(tab.title)
                            .font(.system(size: 10, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(
                        isSelected
                            ? (isDarkBar ? Color.white : palette.accent10)
                            : (isDarkBar ? Color.white.opacity(0.64) : Color.primary.opacity(0.58))
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(
                                    isDarkBar
                                        ? Color.white.opacity(0.14)
                                        : Color.primary.opacity(0.08)
                                )
                                .overlay(
                                    Capsule()
                                        .strokeBorder(
                                            Color.white.opacity(isDarkBar ? 0.16 : 0.32),
                                            lineWidth: 0.6
                                        )
                                )
                                .matchedGeometryEffect(id: "ios-liquid-glass-pill", in: tabNamespace)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .frame(height: 50)
        .padding(5)
        .background {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(isDarkBar ? 0.12 : 0.38),
                                    Color.white.opacity(isDarkBar ? 0.03 : 0.12)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(isDarkBar ? 0.34 : 0.68),
                                    Color.white.opacity(isDarkBar ? 0.08 : 0.22)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.75
                        )
                )
                .shadow(color: Color.black.opacity(isDarkBar ? 0.55 : 0.14), radius: 18, y: 8)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
        .environment(\.colorScheme, isDarkBar ? .dark : .light)
    }
}
