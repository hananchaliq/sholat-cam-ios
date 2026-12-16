import SwiftUI

struct QiblaCompassSheet: View {
    let palette: ThemePalette
    @Environment(\.dismiss) private var dismiss

    @State private var headingService = QiblaHeadingService()
    @State private var manualHeading: Double = 0
    @State private var dialAngle: Double = 0
    @State private var pointerAngle: Double = 0
    @State private var wasAligned = false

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
            ScrollView {
                VStack(spacing: 18) {
                    // GPS & alignment status pill
                    HStack(spacing: 8) {
                        Image(systemName: isAligned ? "checkmark.circle.fill" : "location.north.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(isAligned ? palette.success : palette.accent10)
                        Text(turnHint)
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(isAligned ? palette.success : palette.textPrimary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(
                        Capsule()
                            .fill(isAligned ? palette.successSoft : palette.surface30)
                            .overlay(
                                Capsule()
                                    .strokeBorder(isAligned ? palette.success : palette.borderSubtle, lineWidth: 1.2)
                            )
                    )
                    .animation(.spring(response: 0.3, dampingFraction: 0.8), value: isAligned)

                    // Live Precision Compass Dial
                    ZStack {
                        // Top fixed index indicator
                        RoundedRectangle(cornerRadius: 2)
                            .fill(isAligned ? palette.success : palette.accent10)
                            .frame(width: 4, height: 18)
                            .offset(y: -124)

                        // Outer bezel
                        Circle()
                            .fill(isAligned ? palette.successSoft : palette.surface30)
                            .frame(width: 236, height: 236)
                            .overlay(
                                Circle()
                                    .strokeBorder(isAligned ? palette.success : palette.borderStrong, lineWidth: 2.2)
                            )

                        // Rotating Cardinal Ring
                        ZStack {
                            Circle()
                                .strokeBorder(palette.borderSubtle, lineWidth: 1)
                                .frame(width: 214, height: 214)

                            ForEach(0..<12, id: \.self) { idx in
                                RoundedRectangle(cornerRadius: 1)
                                    .fill(palette.borderStrong)
                                    .frame(width: 1.5, height: 7)
                                    .offset(y: -102)
                                    .rotationEffect(.degrees(Double(idx * 30)))
                            }

                            Text("U")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(palette.danger)
                                .offset(y: -88)
                            Text("S")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(palette.textMuted)
                                .offset(y: 88)
                            Text("T")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(palette.textMuted)
                                .offset(x: 88)
                            Text("B")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(palette.textMuted)
                                .offset(x: -88)
                        }
                        .rotationEffect(.degrees(dialAngle))
                        .animation(.interpolatingSpring(stiffness: 170, damping: 24), value: dialAngle)

                        // Live Qibla Pointer Needle
                        VStack(spacing: 0) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(isAligned ? palette.success : palette.accent10)
                                    .frame(width: 28, height: 28)
                                Image(systemName: "building.columns.fill")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(isAligned ? palette.successForeground : palette.accentForeground)
                            }
                            RoundedRectangle(cornerRadius: 2)
                                .fill(isAligned ? palette.success : palette.accent10)
                                .frame(width: 3, height: 54)
                            Spacer(minLength: 82)
                        }
                        .frame(height: 184)
                        .rotationEffect(.degrees(pointerAngle))
                        .animation(.interpolatingSpring(stiffness: 190, damping: 24), value: pointerAngle)

                        // Center Bearing Hub
                        VStack(spacing: 1) {
                            Text("\(Int(qiblaBearing.rounded()))°")
                                .font(.system(size: 16, weight: .bold, design: .monospaced))
                                .foregroundStyle(palette.textPrimary)
                                .contentTransition(.numericText())
                            Text(QiblaCalculator.cardinalDirection(for: qiblaBearing))
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(palette.accent10)
                        }
                        .frame(width: 68, height: 68)
                        .background(
                            Circle()
                                .fill(palette.base60)
                                .overlay(Circle().strokeBorder(palette.borderStrong, lineWidth: 1.2))
                        )
                    }
                    .frame(height: 260)

                    // Manual dial fallback when running in simulator or compass sensor inactive
                    if !headingService.sensorActive {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Simulasi Arah (Sensor Kompas Belum Aktif)")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(palette.textSecondary)
                                Spacer()
                                Text("\(Int(manualHeading.rounded()))°")
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                    .foregroundStyle(palette.accent10)
                            }
                            Slider(value: $manualHeading, in: 0...359, step: 1)
                                .tint(palette.accent10)
                        }
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(palette.surface30)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                                )
                        )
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
                            : "Menggunakan estimasi Ende NTT · Ketuk ikon GPS kanan atas untuk presisi lokasi saat ini."
                    )
                    .font(.system(size: 11))
                    .foregroundStyle(palette.textMuted)
                    .multilineTextAlignment(.center)
                }
                .padding(20)
            }
            .background(palette.base60.ignoresSafeArea())
            .navigationTitle("Kompas Kiblat Live")
            .navigationBarTitleDisplayMode(.inline)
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
                        .fontWeight(.semibold)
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
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func telemetryBox(title: String, value: String) -> some View {
        VStack(spacing: 3) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(palette.textMuted)
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundStyle(palette.textPrimary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(palette.surface30)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                )
        )
    }
}
