import SwiftUI

struct QiblaCompassSheet: View {
    let palette: ThemePalette
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var headingService = QiblaHeadingService()
    @State private var manualHeading: Double = 0
    @State private var dialAngle: Double = 0
    @State private var pointerAngle: Double = 0
    @State private var wasAligned = false
    @State private var pulseAligned = false

    private var activeHeading: Double {
        headingService.sensorActive ? headingService.headingDegrees : manualHeading
    }

    private var qiblaBearing: Double {
        QiblaCalculator.bearing(latitude: headingService.latitude, longitude: headingService.longitude)
    }

    private var distanceKm: Int {
        QiblaCalculator.distanceToKaabaKm(latitude: headingService.latitude, longitude: headingService.longitude)
    }

    private var delta: Double {
        QiblaCalculator.shortestAngleDelta(from: activeHeading, to: qiblaBearing)
    }

    private var isAligned: Bool {
        QiblaCalculator.isAligned(currentHeading: activeHeading, qiblaBearing: qiblaBearing)
    }

    private var turnHint: String {
        if isAligned { return "Lurus menghadap Kiblat!" }
        return delta > 0
            ? "Putar kanan \(Int(abs(delta).rounded()))°"
            : "Putar kiri \(Int(abs(delta).rounded()))°"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                NoirAmbientBackdrop(palette: palette, accentPhaseColor: isAligned ? palette.success : palette.accent10)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        // GPS & alignment status pill
                        HStack(spacing: 8) {
                            Image(systemName: isAligned ? "checkmark.circle.fill" : "location.north.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(isAligned ? palette.success : palette.accent10)
                                .symbolEffect(.bounce, value: isAligned)
                            Text(turnHint)
                                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                .foregroundStyle(isAligned ? palette.success : palette.textPrimary)
                                .monospacedDigit()
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(
                            Capsule()
                                .fill(isAligned ? palette.successSoft : palette.surface30.opacity(0.92))
                                .overlay(
                                    Capsule()
                                        .strokeBorder(
                                            isAligned ? palette.success : palette.accent10.opacity(0.38),
                                            lineWidth: 1.2
                                        )
                                )
                        )
                        .shadow(color: (isAligned ? palette.success : palette.accent10).opacity(0.24), radius: 12, y: 4)
                        .animation(LivingMotion.liquid, value: isAligned)

                        // Live Precision Compass Dial
                        ZStack {
                            // Expanding alignment aura
                            if isAligned && !reduceMotion {
                                Circle()
                                    .strokeBorder(palette.success.opacity(pulseAligned ? 0.08 : 0.48), lineWidth: 2)
                                    .frame(width: pulseAligned ? 286 : 244, height: pulseAligned ? 286 : 244)
                                    .animation(.easeOut(duration: 1.5).repeatForever(autoreverses: false), value: pulseAligned)
                            }

                            // Top fixed index indicator
                            RoundedRectangle(cornerRadius: 2.5)
                                .fill(isAligned ? palette.success : palette.accent10)
                                .frame(width: 4.5, height: 20)
                                .shadow(color: (isAligned ? palette.success : palette.accent10).opacity(0.65), radius: 6)
                                .offset(y: -130)

                            // Outer obsidian glass bezel
                            Circle()
                                .fill(
                                    RadialGradient(
                                        colors: [
                                            palette.elevated,
                                            palette.surface30,
                                            palette.base60
                                        ],
                                        center: .center,
                                        startRadius: 10,
                                        endRadius: 126
                                    )
                                )
                                .frame(width: 244, height: 244)
                                .overlay(
                                    Circle()
                                        .strokeBorder(
                                            LinearGradient(
                                                colors: isAligned
                                                    ? [palette.success, palette.success.opacity(0.45)]
                                                    : [palette.accent10.opacity(0.65), Color.white.opacity(0.14), palette.accent10.opacity(0.25)],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            ),
                                            lineWidth: 2.2
                                        )
                                )
                                .shadow(color: Color.black.opacity(0.48), radius: 22, y: 10)

                            // Rotating Cardinal & Degree Ring
                            ZStack {
                                Circle()
                                    .strokeBorder(palette.borderSubtle, lineWidth: 1)
                                    .frame(width: 218, height: 218)

                                ForEach(0..<36, id: \.self) { idx in
                                    let isMajor = idx % 3 == 0
                                    RoundedRectangle(cornerRadius: 1)
                                        .fill(isMajor ? palette.textSecondary.opacity(0.8) : palette.borderSubtle)
                                        .frame(width: isMajor ? 1.8 : 1, height: isMajor ? 8 : 4.5)
                                        .offset(y: -103)
                                        .rotationEffect(.degrees(Double(idx * 10)))
                                }

                                Text("U")
                                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(palette.danger)
                                    .offset(y: -86)
                                Text("S")
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundStyle(palette.textMuted)
                                    .offset(y: 86)
                                Text("T")
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundStyle(palette.textMuted)
                                    .offset(x: 86)
                                Text("B")
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundStyle(palette.textMuted)
                                    .offset(x: -86)
                            }
                            .rotationEffect(.degrees(dialAngle))
                            .animation(.interpolatingSpring(stiffness: 170, damping: 24), value: dialAngle)

                            // Live Qibla Pointer Needle
                            VStack(spacing: 0) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(isAligned ? palette.success : palette.accent10)
                                        .frame(width: 30, height: 30)
                                        .shadow(color: (isAligned ? palette.success : palette.accent10).opacity(0.55), radius: 8)
                                    Image(systemName: "building.columns.fill")
                                        .font(.system(size: 12.5, weight: .bold))
                                        .foregroundStyle(isAligned ? palette.successForeground : palette.accentForeground)
                                }
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(isAligned ? palette.success : palette.accent10)
                                    .frame(width: 3, height: 54)
                                Spacer(minLength: 82)
                            }
                            .frame(height: 188)
                            .rotationEffect(.degrees(pointerAngle))
                            .animation(.interpolatingSpring(stiffness: 190, damping: 24), value: pointerAngle)

                            // Center Bearing Hub
                            VStack(spacing: 1) {
                                Text("\(Int(qiblaBearing.rounded()))°")
                                    .font(.system(size: 17, weight: .bold, design: .monospaced))
                                    .monospacedDigit()
                                    .foregroundStyle(palette.textPrimary)
                                    .contentTransition(.numericText())
                                Text(QiblaCalculator.cardinalDirection(for: qiblaBearing))
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundStyle(palette.accent10)
                            }
                            .frame(width: 72, height: 72)
                            .background(
                                Circle()
                                    .fill(palette.base60)
                                    .overlay(Circle().strokeBorder(palette.borderStrong, lineWidth: 1.2))
                            )
                        }
                        .frame(height: 280)

                        // Manual dial fallback when running in simulator or compass sensor inactive
                        if !headingService.sensorActive {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("Simulasi Arah (Sensor Kompas Belum Aktif)")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(palette.textSecondary)
                                    Spacer()
                                    Text("\(Int(manualHeading.rounded()))°")
                                        .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                                        .monospacedDigit()
                                        .foregroundStyle(palette.accent10)
                                }
                                Slider(value: $manualHeading, in: 0...359, step: 1)
                                    .tint(palette.accent10)
                            }
                            .padding(14)
                            .noirGlassCard(palette: palette, cornerRadius: 18)
                        }

                        // Telemetry Cards
                        HStack(spacing: 10) {
                            telemetryBox(
                                title: "Arah Kiblat",
                                value: String(format: "%.1f° %@", qiblaBearing, QiblaCalculator.cardinalDirection(for: qiblaBearing))
                            )
                            telemetryBox(
                                title: "Jarak Ka'bah",
                                value: "\(distanceKm.formatted()) km"
                            )
                        }

                        Text(
                            headingService.hasGPSFix
                                ? "GPS iPhone terkunci · Akurasi magnetik real-time aktif."
                                : "Menggunakan estimasi Ende NTT · Ketuk ikon GPS kiri atas untuk presisi lokasi saat ini."
                        )
                        .font(.system(size: 11))
                        .foregroundStyle(palette.textMuted)
                        .multilineTextAlignment(.center)
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Kompas Kiblat Live")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        Haptics.light()
                        headingService.refreshGPS()
                    } label: {
                        Image(systemName: "location.fill")
                            .foregroundStyle(palette.accent10)
                    }
                    .accessibilityLabel("Perbarui GPS")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Tutup") { dismiss() }
                        .fontWeight(.bold)
                        .foregroundStyle(palette.accent10)
                }
            }
            .onAppear {
                dialAngle = -activeHeading
                pointerAngle = delta
                headingService.start()
            }
            .onDisappear {
                headingService.stop()
            }
            .onChange(of: activeHeading) { _, nextHeading in
                let dialStep = QiblaCalculator.shortestAngleDelta(from: -dialAngle, to: nextHeading)
                dialAngle -= dialStep
                let nextDelta = QiblaCalculator.shortestAngleDelta(from: nextHeading, to: qiblaBearing)
                let ptrStep = QiblaCalculator.shortestAngleDelta(from: pointerAngle, to: nextDelta)
                pointerAngle += ptrStep
            }
            .onChange(of: qiblaBearing) { _, nextBearing in
                let nextDelta = QiblaCalculator.shortestAngleDelta(from: activeHeading, to: nextBearing)
                let ptrStep = QiblaCalculator.shortestAngleDelta(from: pointerAngle, to: nextDelta)
                pointerAngle += ptrStep
            }
            .onChange(of: isAligned) { _, aligned in
                if aligned && !wasAligned {
                    Haptics.success()
                }
                wasAligned = aligned
                pulseAligned = aligned
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func telemetryBox(title: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(palette.textMuted)
            Text(value)
                .font(.system(size: 14.5, weight: .bold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(palette.textPrimary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 13)
        .noirGlassCard(palette: palette, cornerRadius: 18)
    }
}
