import SwiftUI

struct FloatingTabBar: View {
    @Binding var activeTab: AppTab
    let palette: ThemePalette
    let hasPhoto: Bool
    let batchCount: Int

    @Namespace private var tabNamespace
    @State private var scrubX: CGFloat?
    @State private var lastScrubIndex: Int?
    @State private var pressedTab: AppTab?

    private let tabs = AppTab.allCases

    var body: some View {
        let isDarkBar = activeTab == .camera || palette.isDark

        GeometryReader { geo in
            let innerWidth = max(1, geo.size.width - 10)
            let slotWidth = innerWidth / CGFloat(max(1, tabs.count))

            ZStack(alignment: .leading) {
                // Interactive Liquid Glass Lens following finger drag or snapped active tab
                if let dragX = scrubX {
                    let clampedX = min(max(0, dragX - slotWidth / 2), innerWidth - slotWidth)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    palette.accent10.opacity(0.32),
                                    Color.white.opacity(isDarkBar ? 0.14 : 0.28)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(palette.accent10.opacity(0.55), lineWidth: 0.9)
                        )
                        .frame(width: slotWidth, height: 52)
                        .offset(x: clampedX)
                        .shadow(color: palette.accent10.opacity(0.28), radius: 10, y: 2)
                        .animation(.interactiveSpring(response: 0.24, dampingFraction: 0.78), value: dragX)
                }

                HStack(spacing: 0) {
                    ForEach(Array(tabs.enumerated()), id: \.element.id) { idx, tab in
                        let isSelected = activeTab == tab
                        let isScrubHovered = scrubX != nil && lastScrubIndex == idx
                        let isHighlighted = scrubX != nil ? isScrubHovered : isSelected
                        let showReadyDot = tab == .submit && hasPhoto && !isSelected

                        Button {
                            guard activeTab != tab else { return }
                            Haptics.selection()
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.72)) {
                                activeTab = tab
                            }
                        } label: {
                            VStack(spacing: 3) {
                                ZStack(alignment: .topTrailing) {
                                    Image(systemName: tab.systemImage)
                                        .font(.system(size: isHighlighted ? 19 : 17.5, weight: isHighlighted ? .semibold : .medium))
                                        .symbolRenderingMode(.hierarchical)
                                        .symbolEffect(.bounce.up, value: activeTab == tab)
                                        .scaleEffect(isHighlighted ? 1.06 : 1.0)

                                    if tab == .gallery && batchCount > 0 {
                                        Text(batchCount > 99 ? "99+" : "\(batchCount)")
                                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                            .foregroundStyle(palette.accentForeground)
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
                                    .font(.system(size: 10, weight: isHighlighted ? .bold : .medium, design: .rounded))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(
                                isHighlighted
                                    ? palette.accent10
                                    : (isDarkBar ? Color.white.opacity(0.62) : Color.primary.opacity(0.58))
                            )
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .scaleEffect(pressedTab == tab ? 0.92 : 1.0)
                            .background {
                                if isSelected && scrubX == nil {
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [
                                                    Color.white.opacity(isDarkBar ? 0.16 : 0.42),
                                                    Color.white.opacity(isDarkBar ? 0.06 : 0.18)
                                                ],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .overlay(
                                            Capsule()
                                                .strokeBorder(
                                                    LinearGradient(
                                                        colors: [
                                                            Color.white.opacity(isDarkBar ? 0.32 : 0.72),
                                                            palette.accent10.opacity(0.28)
                                                        ],
                                                        startPoint: .topLeading,
                                                        endPoint: .bottomTrailing
                                                    ),
                                                    lineWidth: 0.75
                                                )
                                        )
                                        .matchedGeometryEffect(id: "ios27-liquid-lens", in: tabNamespace)
                                        .shadow(color: palette.accent10.opacity(0.18), radius: 8, y: 2)
                                }
                            }
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .simultaneousGesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { _ in
                                    if pressedTab != tab { pressedTab = tab }
                                }
                                .onEnded { _ in
                                    pressedTab = nil
                                }
                        )
                        .accessibilityLabel(tab.title)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }
            .padding(5)
            .background {
                Capsule()
                    .fill(.ultraThinMaterial)
                    .overlay(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(isDarkBar ? 0.10 : 0.38),
                                        Color(hex: 0x0A0A0C).opacity(isDarkBar ? 0.42 : 0.04)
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
                                        Color.white.opacity(isDarkBar ? 0.36 : 0.72),
                                        Color.white.opacity(isDarkBar ? 0.07 : 0.18)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.85
                            )
                    )
                    .shadow(color: Color.black.opacity(isDarkBar ? 0.65 : 0.14), radius: 22, y: 10)
            }
            .scaleEffect(scrubX != nil ? 1.03 : 1.0)
            .animation(.spring(response: 0.28, dampingFraction: 0.76), value: scrubX != nil)
            .gesture(
                DragGesture(minimumDistance: 8, coordinateSpace: .local)
                    .onChanged { value in
                        let localX = min(max(0, value.location.x - 5), innerWidth)
                        scrubX = localX
                        let idx = min(tabs.count - 1, max(0, Int(localX / slotWidth)))
                        if lastScrubIndex != idx {
                            lastScrubIndex = idx
                            Haptics.selection()
                            withAnimation(.spring(response: 0.26, dampingFraction: 0.76)) {
                                activeTab = tabs[idx]
                            }
                        }
                    }
                    .onEnded { value in
                        let localX = min(max(0, value.location.x - 5), innerWidth)
                        let idx = min(tabs.count - 1, max(0, Int(localX / slotWidth)))
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.76)) {
                            activeTab = tabs[idx]
                            scrubX = nil
                            lastScrubIndex = nil
                        }
                    }
            )
        }
        .frame(height: 62)
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
        .environment(\.colorScheme, isDarkBar ? .dark : .light)
    }
}
