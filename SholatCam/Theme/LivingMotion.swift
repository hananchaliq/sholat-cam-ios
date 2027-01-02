import SwiftUI
import UIKit

// MARK: - Hardware-Accelerated iOS 27 Liquid Glass Backdrop

/// Native UIKit CABackdropLayer blur that tracks ScrollView motion at 60/120Hz ProMotion
/// with zero CPU capture overhead. Always keeps alpha = 1.0 per UIKit backdrop contract.
struct NoirGlassBackdropView: UIViewRepresentable {
    let isDark: Bool
    var style: UIBlurEffect.Style? = nil

    final class Coordinator {
        var lastStyle: UIBlurEffect.Style?
        var lastUIStyle: UIUserInterfaceStyle?
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    private var resolvedStyle: UIBlurEffect.Style {
        if let style { return style }
        return isDark ? .systemThinMaterialDark : .systemThinMaterialLight
    }

    func makeUIView(context: Context) -> UIVisualEffectView {
        let targetStyle = resolvedStyle
        let targetUIStyle: UIUserInterfaceStyle = isDark ? .dark : .light
        let view = UIVisualEffectView(effect: UIBlurEffect(style: targetStyle))
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.clipsToBounds = true
        view.overrideUserInterfaceStyle = targetUIStyle
        context.coordinator.lastStyle = targetStyle
        context.coordinator.lastUIStyle = targetUIStyle
        return view
    }

    func updateUIView(_ uiView: UIVisualEffectView, context: Context) {
        let targetStyle = resolvedStyle
        let targetUIStyle: UIUserInterfaceStyle = isDark ? .dark : .light
        if context.coordinator.lastUIStyle != targetUIStyle {
            uiView.overrideUserInterfaceStyle = targetUIStyle
            context.coordinator.lastUIStyle = targetUIStyle
        }
        // Only rebuild UIBlurEffect when style actually changes — prevents CABackdropLayer teardown every frame
        if context.coordinator.lastStyle != targetStyle {
            uiView.effect = UIBlurEffect(style: targetStyle)
            context.coordinator.lastStyle = targetStyle
        }
    }
}

// MARK: - Physical Spring Motion Tokens (Emil Kowalski / iOS 27 Craft)

enum LivingMotion {
    /// Ultra-crisp tactile tap response (~240ms, zero sloppy wobble)
    static let snap = Animation.spring(response: 0.28, dampingFraction: 0.78)
    /// Lively liquid morph for tab lens, segmented pills, and expanding cards
    static let liquid = Animation.spring(response: 0.34, dampingFraction: 0.72)
    /// Elastic bounce for icon badges, checkmarks, and loupe hover
    static let bouncy = Animation.spring(response: 0.36, dampingFraction: 0.64)
    /// Smooth atmospheric reveal for screen entrances
    static let reveal = Animation.spring(response: 0.44, dampingFraction: 0.84)
    /// Fast interactive scrub tracking for drag-to-switch navigation
    static let scrub = Animation.interactiveSpring(response: 0.20, dampingFraction: 0.76)
}

// MARK: - Tactile Spring Press ButtonStyle

struct TactileSpringButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.965
    var pressedOpacity: Double = 0.92

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? pressedScale : 1.0)
            .opacity(configuration.isPressed ? pressedOpacity : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.76), value: configuration.isPressed)
    }
}

// MARK: - iOS 27 Noir Liquid Glass Surface Modifiers

struct NoirGlassCardModifier: ViewModifier {
    let palette: ThemePalette
    var cornerRadius: CGFloat = 24
    var tintAccent: Bool = false
    var elevated: Bool = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(
                ZStack {
                    shape
                        .fill(
                            LinearGradient(
                                colors: [
                                    (elevated ? palette.elevated : palette.surface30).opacity(palette.isDark ? 0.92 : 0.96),
                                    palette.surface30.opacity(palette.isDark ? 0.84 : 0.92)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    if tintAccent {
                        shape
                            .fill(
                                LinearGradient(
                                    colors: [
                                        palette.accent10.opacity(0.14),
                                        palette.accent10.opacity(0.02),
                                        Color.clear
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
                }
            )
            .overlay(
                shape
                    .strokeBorder(
                        LinearGradient(
                            colors: tintAccent
                                ? [
                                    palette.accent10.opacity(0.45),
                                    Color.white.opacity(palette.isDark ? 0.14 : 0.28),
                                    palette.accent10.opacity(0.16)
                                ]
                                : [
                                    Color.white.opacity(palette.isDark ? 0.18 : 0.55),
                                    Color.white.opacity(palette.isDark ? 0.06 : 0.16),
                                    Color.white.opacity(palette.isDark ? 0.11 : 0.32)
                                ],
                            startPoint: UnitPoint(x: 0.12, y: 0.0),
                            endPoint: UnitPoint(x: 0.88, y: 1.0)
                        ),
                        lineWidth: 0.9
                    )
            )
            .shadow(color: Color.black.opacity(palette.isDark ? 0.22 : 0.06), radius: 8, y: 4)
    }
}

struct NoirGlassPillModifier: ViewModifier {
    let palette: ThemePalette
    var isActive: Bool = false

    func body(content: Content) -> some View {
        content
            .background(
                Capsule()
                    .fill(isActive ? palette.accent10 : palette.surface30.opacity(0.92))
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                LinearGradient(
                                    colors: isActive
                                        ? [Color.white.opacity(0.45), palette.accent10.opacity(0.2)]
                                        : [Color.white.opacity(palette.isDark ? 0.18 : 0.45), Color.white.opacity(0.05)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.85
                            )
                    )
            )
            .shadow(color: isActive ? palette.accent10.opacity(0.28) : Color.black.opacity(0.22), radius: isActive ? 10 : 6, y: 3)
    }
}

// MARK: - Staggered Entrance Animation

struct StaggeredEntranceModifier: ViewModifier {
    let index: Int
    let trigger: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    func body(content: Content) -> some View {
        content
            .opacity(reduceMotion || appeared ? 1 : 0)
            .offset(y: reduceMotion || appeared ? 0 : 10)
            .onAppear {
                guard !appeared else { return }
                if reduceMotion {
                    appeared = true
                } else {
                    let delay = Double(min(index, 5)) * 0.032
                    withAnimation(LivingMotion.snap.delay(delay)) {
                        appeared = true
                    }
                }
            }
            .onChange(of: trigger) { _, active in
                guard active, !reduceMotion else { return }
                appeared = false
                let delay = Double(min(index, 5)) * 0.032
                withAnimation(LivingMotion.snap.delay(delay)) {
                    appeared = true
                }
            }
    }
}

// MARK: - Living Noir Ambient Backdrop (Camera Solar Gold Aura)

struct NoirAmbientBackdrop: View {
    let palette: ThemePalette
    var accentPhaseColor: Color? = nil

    var body: some View {
        ZStack {
            palette.base60

            if palette.isDark {
                // Pre-composited static studio aura (zero per-frame GPU redraw behind blur views)
                RadialGradient(
                    colors: [
                        (accentPhaseColor ?? palette.accent10).opacity(0.11),
                        palette.accent10.opacity(0.025),
                        Color.clear
                    ],
                    center: UnitPoint(x: 0.78, y: 0.08),
                    startRadius: 12,
                    endRadius: 340
                )

                RadialGradient(
                    colors: [
                        palette.success.opacity(0.055),
                        Color.clear
                    ],
                    center: UnitPoint(x: 0.12, y: 0.86),
                    startRadius: 10,
                    endRadius: 280
                )
            }
        }
        .drawingGroup(opaque: true)
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

// MARK: - Shimmering Progress Bar

struct SolarProgressRail: View {
    let progress: Double
    let palette: ThemePalette
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geo in
            let clamped = min(max(0, progress), 1)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(palette.fill)
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [palette.accent10, palette.accent10.opacity(0.75)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(height, geo.size.width * clamped))
                    .shadow(color: palette.accent10.opacity(0.45), radius: 6, y: 0)
                    .animation(LivingMotion.liquid, value: clamped)
            }
        }
        .frame(height: height)
    }
}

// MARK: - Convenience View Extensions

extension View {
    func noirGlassCard(
        palette: ThemePalette,
        cornerRadius: CGFloat = 24,
        tintAccent: Bool = false,
        elevated: Bool = false
    ) -> some View {
        modifier(NoirGlassCardModifier(palette: palette, cornerRadius: cornerRadius, tintAccent: tintAccent, elevated: elevated))
    }

    func noirGlassPill(palette: ThemePalette, isActive: Bool = false) -> some View {
        modifier(NoirGlassPillModifier(palette: palette, isActive: isActive))
    }

    func staggeredEntrance(index: Int, trigger: Bool = false) -> some View {
        modifier(StaggeredEntranceModifier(index: index, trigger: trigger))
    }
}
