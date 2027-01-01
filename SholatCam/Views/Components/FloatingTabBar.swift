import SwiftUI

/// iOS 27 WhatsApp / Telegram-inspired Floating Liquid Glass Navigation Dock
/// Features a hardware-accelerated glass pill with elastic finger-scrubbing Liquid Loupe,
/// velocity stretch physics, SF Symbol bounce animations, and a detached circular Settings orb.
struct FloatingTabBar: View {
    @Binding var activeTab: AppTab
    let palette: ThemePalette
    let hasPhoto: Bool
    let batchCount: Int
    let onOpenSettings: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var pillNS
    @State private var scrubX: CGFloat?
    @State private var scrubVelocity: CGFloat = 0
    @State private var lastDragX: CGFloat = 0
    @State private var lastScrubIndex: Int?
    @State private var bounceTab: AppTab?
    @State private var bounceTick: Int = 0

    private let tabs = AppTab.allCases

    var body: some View {
        let isCameraTab = activeTab == .camera
        let isDarkBar = isCameraTab || palette.isDark
        let isScrubbing = scrubX != nil

        HStack(spacing: 10) {
            // Main 4-Tab Liquid Glass Pill
            GeometryReader { geo in
                let innerWidth = max(1, geo.size.width - 10)
                let slotWidth = innerWidth / CGFloat(max(1, tabs.count))

                ZStack(alignment: .leading) {
                    // Elastic Liquid Loupe Lens during finger scrub (WhatsApp / Telegram iOS 27 physics)
                    if let dragX = scrubX {
                        let stretch = min(14, abs(scrubVelocity) * 0.22)
                        let loupeW = min(innerWidth, slotWidth + 6 + stretch)
                        let clampedX = min(max(0, dragX - loupeW / 2), innerWidth - loupeW)

                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        palette.accent10.opacity(0.38),
                                        palette.accent10.opacity(0.18),
                                        Color.white.opacity(isDarkBar ? 0.10 : 0.24)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(
                                        LinearGradient(
                                            colors: [
                                                Color.white.opacity(0.75),
                                                palette.accent10.opacity(0.65),
                                                Color.white.opacity(0.22)
                                            ],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        ),
                                        lineWidth: 1.1
                                    )
                            )
                            .frame(width: loupeW, height: 54)
                            .offset(x: clampedX)
                            .shadow(color: palette.accent10.opacity(0.36), radius: 14, y: 3)
                            .animation(LivingMotion.scrub, value: dragX)
                    }

                    HStack(spacing: 0) {
                        ForEach(Array(tabs.enumerated()), id: \.element.id) { idx, tab in
                            let isSelected = activeTab == tab
                            let isScrubHovered = isScrubbing && lastScrubIndex == idx
                            let isHighlighted = isScrubbing ? isScrubHovered : isSelected
                            let showReadyDot = tab == .submit && hasPhoto && !isSelected

                            Button {
                                if activeTab != tab {
                                    Haptics.selection()
                                    bounceTab = tab
                                    bounceTick += 1
                                    withAnimation(LivingMotion.liquid) {
                                        activeTab = tab
                                    }
                                } else {
                                    Haptics.light()
                                    bounceTab = tab
                                    bounceTick += 1
                                }
                            } label: {
                                VStack(spacing: 3) {
                                    ZStack(alignment: .topTrailing) {
                                        Image(systemName: tab.systemImage)
                                            .font(.system(size: isScrubHovered ? 20 : 18, weight: isHighlighted ? .bold : .medium))
                                            .symbolRenderingMode(.hierarchical)
                                            .symbolEffect(.bounce, value: bounceTab == tab ? bounceTick : 0)
                                            .foregroundStyle(
                                                isHighlighted
                                                    ? palette.accent10
                                                    : (isDarkBar ? Color.white.opacity(0.62) : palette.textMuted)
                                            )
                                            .scaleEffect(isScrubHovered ? 1.18 : (isSelected ? 1.05 : 0.96))

                                        if tab == .gallery && batchCount > 0 {
                                            Text("\(min(batchCount, 99))")
                                                .font(.system(size: 9, weight: .black, design: .rounded))
                                                .monospacedDigit()
                                                .foregroundStyle(palette.accentForeground)
                                                .padding(.horizontal, 4.5)
                                                .frame(minWidth: 16, minHeight: 16)
                                                .background(Capsule().fill(palette.accent10))
                                                .overlay(Capsule().strokeBorder(Color.black.opacity(0.55), lineWidth: 1))
                                                .offset(x: 11, y: -5)
                                                .transition(.scale.combined(with: .opacity))
                                        } else if showReadyDot {
                                            Circle()
                                                .fill(palette.success)
                                                .frame(width: 8, height: 8)
                                                .overlay(Circle().strokeBorder(Color.black.opacity(0.6), lineWidth: 1.2))
                                                .shadow(color: palette.success.opacity(0.65), radius: 4)
                                                .offset(x: 6, y: -3)
                                                .transition(.scale)
                                        }
                                    }

                                    Text(tab.title)
                                        .font(.system(size: 10, weight: isHighlighted ? .bold : .semibold, design: .rounded))
                                        .foregroundStyle(
                                            isHighlighted
                                                ? palette.accent10
                                                : (isDarkBar ? Color.white.opacity(0.56) : palette.textMuted)
                                        )
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background {
                                    if isSelected && !isScrubbing {
                                        Capsule()
                                            .fill(
                                                LinearGradient(
                                                    colors: [
                                                        palette.accent10.opacity(isDarkBar ? 0.22 : 0.20),
                                                        palette.accent10.opacity(isDarkBar ? 0.10 : 0.08)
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
                                                                palette.accent10.opacity(0.55),
                                                                Color.white.opacity(0.14)
                                                            ],
                                                            startPoint: .top,
                                                            endPoint: .bottom
                                                        ),
                                                        lineWidth: 0.9
                                                    )
                                            )
                                            .shadow(color: palette.accent10.opacity(0.22), radius: 8, y: 2)
                                            .matchedGeometryEffect(id: "active-liquid-pill", in: pillNS)
                                    }
                                }
                                .contentShape(Rectangle())
                                .animation(LivingMotion.bouncy, value: isHighlighted)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(tab.title)
                            .accessibilityAddTraits(isSelected ? .isSelected : [])
                        }
                    }
                }
                .padding(5)
                .background(
                    ZStack {
                        NoirGlassBackdropView(isDark: isDarkBar, style: isDarkBar ? .systemThinMaterialDark : .systemThinMaterialLight)
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: isDarkBar
                                        ? [Color(hex: 0x16161C).opacity(0.76), Color(hex: 0x0A0A0E).opacity(0.84)]
                                        : [Color.white.opacity(0.78), Color.white.opacity(0.62)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        // Subtle top liquid catchlight sheen
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(isDarkBar ? 0.13 : 0.45),
                                        Color.clear
                                    ],
                                    startPoint: .top,
                                    endPoint: .center
                                )
                            )
                    }
                    .clipShape(Capsule())
                )
                .overlay(
                    // 152deg diagonal Apple Liquid Glass specular rim
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: isDarkBar
                                    ? [
                                        Color.white.opacity(0.34),
                                        Color.white.opacity(0.10),
                                        Color.white.opacity(0.06),
                                        palette.accent10.opacity(isScrubbing ? 0.45 : 0.22)
                                    ]
                                    : [
                                        Color.white.opacity(0.92),
                                        Color.white.opacity(0.32),
                                        Color.white.opacity(0.18),
                                        Color.white.opacity(0.78)
                                    ],
                                startPoint: UnitPoint(x: 0.12, y: 0.0),
                                endPoint: UnitPoint(x: 0.88, y: 1.0)
                            ),
                            lineWidth: 1.0
                        )
                )
                .shadow(color: Color.black.opacity(isDarkBar ? 0.55 : 0.16), radius: isScrubbing ? 24 : 18, y: 10)
                .scaleEffect(isScrubbing && !reduceMotion ? 1.025 : 1.0)
                .animation(LivingMotion.snap, value: isScrubbing)
                .gesture(
                    DragGesture(minimumDistance: 6, coordinateSpace: .local)
                        .onChanged { value in
                            let localX = min(max(0, value.location.x - 5), innerWidth)
                            scrubVelocity = localX - lastDragX
                            lastDragX = localX
                            scrubX = localX

                            let idx = min(tabs.count - 1, max(0, Int(localX / slotWidth)))
                            if lastScrubIndex != idx {
                                lastScrubIndex = idx
                                Haptics.selection()
                                withAnimation(LivingMotion.scrub) {
                                    activeTab = tabs[idx]
                                }
                            }
                        }
                        .onEnded { value in
                            let localX = min(max(0, value.location.x - 5), innerWidth)
                            let idx = min(tabs.count - 1, max(0, Int(localX / slotWidth)))
                            bounceTab = tabs[idx]
                            bounceTick += 1
                            withAnimation(LivingMotion.liquid) {
                                activeTab = tabs[idx]
                                scrubX = nil
                                scrubVelocity = 0
                                lastScrubIndex = nil
                            }
                        }
                )
            }
            .frame(height: 64)

            // Detached Circular Liquid Glass Orb (WhatsApp / Telegram iOS 27 satellite button)
            if !isCameraTab {
                Button {
                    Haptics.medium()
                    onOpenSettings()
                } label: {
                    ZStack {
                        NoirGlassBackdropView(isDark: isDarkBar, style: isDarkBar ? .systemThinMaterialDark : .systemThinMaterialLight)
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: isDarkBar
                                        ? [Color(hex: 0x1A1A22).opacity(0.82), Color(hex: 0x0B0B10).opacity(0.88)]
                                        : [Color.white.opacity(0.82), Color.white.opacity(0.65)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(isDarkBar ? 0.36 : 0.90),
                                        Color.white.opacity(0.08),
                                        palette.accent10.opacity(0.32)
                                    ],
                                    startPoint: UnitPoint(x: 0.12, y: 0.0),
                                    endPoint: UnitPoint(x: 0.88, y: 1.0)
                                ),
                                lineWidth: 1.0
                            )
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(palette.accent10)
                    }
                    .frame(width: 60, height: 60)
                    .clipShape(Circle())
                    .shadow(color: Color.black.opacity(isDarkBar ? 0.50 : 0.14), radius: 16, y: 8)
                }
                .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.90))
                .accessibilityLabel("Buka pengaturan aplikasi")
                .transition(.scale(scale: 0.72).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
        .animation(LivingMotion.liquid, value: isCameraTab)
        .environment(\.colorScheme, isDarkBar ? .dark : .light)
    }
}
