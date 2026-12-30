import SwiftUI

struct CameraView: View {
    @Environment(AppState.self) private var appState

    @State private var camera = CameraController()
    @State private var clockState: CameraClockState = .default
    @State private var activeTemplateID: String?
    @State private var isCapturing = false
    @State private var flashVisible = false
    @State private var pinchBaseZoom: CGFloat = 1.0

    private var palette: ThemePalette { appState.palette }
    private var aspectRatio: AspectRatioOption { appState.cameraAspectRatio }
    private let zoomPresets: [CGFloat] = [0.5, 1.0, 1.5, 2.0, 3.0]
    private let nudgeOptions: [Int] = [-5, -1, 1, 5]

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 14) {
                    viewfinderCard
                    zoomSliderRow
                    shutterDock
                    realTimeClockAndWatermarkPanel
                    MissingPrayerTemplatesCard(
                        history: appState.history,
                        dailyTimes: appState.dailyTimes,
                        palette: palette,
                        activeTemplateID: activeTemplateID,
                        onSelectTemplate: applyMissingTemplate,
                        onClearTemplate: resetToPhoneClock
                    )
                    .id("missing-templates-card")
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 108)
            }
            .scrollDismissesKeyboard(.interactively)
            .onAppear {
                camera.start()
                #if DEBUG
                let args = ProcessInfo.processInfo.arguments
                if args.contains("--preview-screen") {
                    if args.contains("--preview-missing-templates") || args.contains("--preview-custom-clock") {
                        let slots = MissingPrayerTemplates.computeMissingSlots(
                            history: appState.history,
                            now: Date(),
                            dailyTimes: appState.dailyTimes
                        )
                        if let pick = slots.first(where: { $0.canonicalPrayer == .dzuhur }) ?? slots.first {
                            applyMissingTemplate(pick)
                        } else {
                            clockState = CameraClock.applyCustomTime(now: Date(), state: .default, timeString: "12:15")
                        }
                    }
                    if args.contains("--preview-missing-templates") {
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 450_000_000)
                            proxy.scrollTo("missing-templates-card", anchor: .bottom)
                        }
                    }
                    return
                }
                #endif
                appState.locationService.requestLocation()
            }
            .onDisappear {
                camera.stop()
            }
        }
    }

    private func applyMissingTemplate(_ slot: MissingPrayerSlot) {
        let now = Date()
        let withDate = CameraClock.applyCustomDate(now: now, state: .default, dateString: slot.tanggal)
        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
            clockState = CameraClock.applyCustomTime(now: now, state: withDate, timeString: slot.suggestedTime)
            activeTemplateID = slot.id
        }
    }

    private func resetToPhoneClock() {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
            clockState = .default
            activeTemplateID = nil
        }
    }

    private var viewfinderCard: some View {
        ZStack {
            // Live Camera Layer or Simulator Fallback
            if let errorMsg = camera.errorMessage {
                VStack(spacing: 12) {
                    Image(systemName: "camera.metering.unknown")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(palette.warning)
                    Text("Kamera belum aktif")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(errorMsg)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.white.opacity(0.75))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)

                    HStack(spacing: 10) {
                        Button("Coba Lagi") {
                            camera.start()
                        }
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 40)
                        .background(RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.14)))

                        Button("Pilih Galeri") {
                            appState.activeTab = .gallery
                        }
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(palette.accentForeground)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 40)
                        .background(RoundedRectangle(cornerRadius: 12).fill(palette.accent10))
                    }
                }
            } else if camera.isSimulatorFallback {
                ZStack {
                    LinearGradient(
                        colors: [Color(hex: 0x131D30), Color(hex: 0x090D16)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    VStack(spacing: 8) {
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 42, weight: .light))
                            .foregroundStyle(.white.opacity(0.35))
                        Text("Mode Preview Simulator")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    .offset(y: -28)
                }
            } else {
                CameraPreviewRepresentable(session: camera.session) { devicePt, viewPt in
                    Haptics.light()
                    camera.focus(at: devicePt, viewPoint: viewPt)
                }
                .gesture(
                    MagnifyGesture()
                        .onChanged { value in
                            camera.setZoom(pinchBaseZoom * value.magnification)
                        }
                        .onEnded { _ in
                            pinchBaseZoom = camera.zoomFactor
                        }
                )
            }

            // Focus Reticle Indicator
            if let pt = camera.focusIndicatorPoint {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(palette.accent10, lineWidth: 1.8)
                    .frame(width: 64, height: 64)
                    .position(pt)
                    .transition(.scale.combined(with: .opacity))
            }

            // Top HUD Overlay
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Button {
                        Haptics.light()
                        appState.locationService.requestLocation()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "location.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(
                                    appState.locationService.locationInfo != nil
                                        ? Color(hex: 0x34D399)
                                        : palette.warning
                                )
                            Text(gpsStatusLabel)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 11)
                        .frame(minHeight: 34)
                        .background(Capsule().fill(Color.black.opacity(0.58)))
                        .overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    if !clockState.syncToPhone {
                        TimelineView(.periodic(from: .now, by: 1.0)) { ctx in
                            let t = CameraClock.effectiveTime(now: ctx.date, state: clockState)
                            HStack(spacing: 4) {
                                Image(systemName: "clock.fill")
                                    .font(.system(size: 10, weight: .bold))
                                Text(CameraClock.formatClockWithSeconds(t))
                                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                    .monospacedDigit()
                            }
                            .foregroundStyle(Color(hex: 0xFEF3C7))
                            .padding(.horizontal, 9)
                            .frame(minHeight: 30)
                            .background(Capsule().fill(Color(hex: 0xD97706).opacity(0.45)))
                            .overlay(Capsule().strokeBorder(Color(hex: 0xFCD34D).opacity(0.5), lineWidth: 1))
                        }
                    }

                    Spacer()

                    Button {
                        Haptics.light()
                        camera.switchCamera()
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath.camera.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(Circle().fill(Color.black.opacity(0.58)))
                            .overlay(Circle().strokeBorder(.white.opacity(0.16), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Ganti kamera depan atau belakang")
                }

                // Aspect Ratio Floating Segmented Pill
                HStack(spacing: 3) {
                    ForEach(AspectRatioOption.allCases) { opt in
                        let selected = aspectRatio == opt
                        Button {
                            Haptics.selection()
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                appState.cameraAspectRatio = opt
                            }
                        } label: {
                            Text(opt.rawValue)
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(selected ? palette.accentForeground : .white.opacity(0.85))
                                .padding(.horizontal, 10)
                                .frame(minHeight: 26)
                                .background(
                                    Capsule().fill(selected ? palette.accent10 : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(Capsule().fill(Color.black.opacity(0.56)))
                .overlay(Capsule().strokeBorder(.white.opacity(0.15), lineWidth: 1))

                Spacer()

                // Zoom Quick Pills
                if camera.errorMessage == nil {
                    HStack(spacing: 3) {
                        ForEach(zoomPresets, id: \.self) { preset in
                            let selected = abs(camera.zoomFactor - preset) < 0.12
                            Button {
                                Haptics.selection()
                                camera.setZoom(preset)
                                pinchBaseZoom = preset
                            } label: {
                                Text(preset == floor(preset) ? "\(Int(preset))x" : String(format: "%.1fx", preset))
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundStyle(selected ? palette.accentForeground : .white.opacity(0.9))
                                    .frame(minWidth: 36, minHeight: 28)
                                    .background(Capsule().fill(selected ? palette.accent10 : Color.clear))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(4)
                    .background(Capsule().fill(Color.black.opacity(0.60)))
                    .overlay(Capsule().strokeBorder(.white.opacity(0.15), lineWidth: 1))
                }

                // Live GPS Map Camera Watermark Preview
                if camera.errorMessage == nil {
                    liveWatermarkOverlay
                }
            }
            .padding(12)

            // 6-Blade Mechanical Aperture Shutter Snap + Flash
            if flashVisible {
                ZStack {
                    Color.black.opacity(0.55)
                    ZStack {
                        Circle()
                            .strokeBorder(palette.accent10, lineWidth: 3)
                            .frame(width: 112, height: 112)
                        ForEach(0..<6, id: \.self) { idx in
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color(hex: 0x061616).opacity(0.9))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .strokeBorder(palette.accent10.opacity(0.7), lineWidth: 1.2)
                                )
                                .frame(width: 28, height: 42)
                                .offset(y: -26)
                                .rotationEffect(.degrees(Double(idx) * 60.0))
                        }
                    }
                    Color.white.opacity(0.65)
                }
                .allowsHitTesting(false)
                .transition(.opacity.combined(with: .scale(scale: 1.18)))
            }
        }
        .aspectRatio(aspectRatio.numericRatio, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .background(Color(hex: 0x090C12))
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(palette.borderSubtle, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.32), radius: 18, y: 8)
    }

    private var gpsStatusLabel: String {
        if appState.locationService.isLoading { return "Mengunci GPS..." }
        if let loc = appState.locationService.locationInfo {
            if let acc = loc.accuracy {
                return "GPS ±\(Int(round(acc)))m"
            }
            return "GPS Aktif"
        }
        return "Refresh GPS"
    }

    private var liveWatermarkOverlay: some View {
        let loc = appState.locationService.locationInfo
        let tile = loc.map { LocationService.latLngToTile(latitude: $0.latitude, longitude: $0.longitude) }
        let rawNote = appState.profile.customNote.trimmingCharacters(in: .whitespacesAndNewlines)
        let noteText = (rawNote.isEmpty || rawNote == "Captured by GPS Map Hanan")
            ? "Captured by GPS Map Camera"
            : rawNote
        let cardColor = Color(red: 28.0 / 255.0, green: 22.0 / 255.0, blue: 18.0 / 255.0, opacity: 0.78)

        return HStack(alignment: .bottom, spacing: 8) {
            // Satellite Mini-Map (4:5 aspect ratio, no white border, teardrop pin tip at center)
            ZStack {
                if let tileURL = tile?.tileURL {
                    AsyncImage(url: tileURL) { phase in
                        if let img = phase.image {
                            img.resizable().scaledToFill()
                        } else {
                            Color(hex: 0x141A26)
                        }
                    }
                } else {
                    Color(hex: 0x141A26)
                }

                // Teardrop pin with tip anchored at exact center
                TeardropPinShape()
                    .fill(Color(red: 230.0 / 255.0, green: 40.0 / 255.0, blue: 37.0 / 255.0))
                    .overlay(TeardropPinShape().stroke(Color.white, lineWidth: 1.5))
                    .overlay(
                        Circle()
                            .fill(Color.white)
                            .frame(width: 6, height: 6)
                            .offset(y: -4)
                    )
                    .frame(width: 18, height: 24)
                    .offset(y: -12)
                    .shadow(color: .black.opacity(0.45), radius: 2, y: 1)
            }
            .frame(width: 74, height: 92)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            // Unified Folder-Tab Right Card
            VStack(alignment: .trailing, spacing: 0) {
                // Top-right attached badge
                HStack(spacing: 5) {
                    GpsMapCameraMiniIcon()
                        .frame(width: 14, height: 14)

                    Text("GPS Map Camera")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 8,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: 8,
                        style: .continuous
                    )
                    .fill(cardColor)
                )

                // Main Info Card
                VStack(alignment: .leading, spacing: 1.5) {
                    Text(loc?.regionTitle ?? "Menunggu lokasi GPS...")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(loc?.fullAddress ?? appState.locationService.errorMessage ?? "Aktifkan izin lokasi untuk alamat lengkap")
                        .font(.system(size: 8.5))
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(
                        loc.map { String(format: "Lat %.6f, Long %.6f", $0.latitude, $0.longitude) }
                            ?? "Lat -, Long -"
                    )
                    .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.92))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                    TimelineView(.periodic(from: .now, by: 1.0)) { ctx in
                        let t = CameraClock.effectiveTime(now: ctx.date, state: clockState)
                        Text(PrayerDetector.formatWatermarkTimestamp(t))
                            .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }

                    Text("Note : \(noteText)")
                        .font(.system(size: 8.5))
                        .foregroundStyle(.white.opacity(0.9))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 10,
                        bottomLeadingRadius: 10,
                        bottomTrailingRadius: 10,
                        topTrailingRadius: 0,
                        style: .continuous
                    )
                    .fill(cardColor)
                )
            }
        }
    }

    private struct TeardropPinShape: Shape {
        func path(in rect: CGRect) -> Path {
            let cx = rect.midX
            let r = rect.width * 0.42
            let headY = rect.minY + r + 1
            var path = Path()
            path.move(to: CGPoint(x: cx, y: rect.maxY))
            path.addCurve(
                to: CGPoint(x: cx - r, y: headY),
                control1: CGPoint(x: cx - r * 0.5, y: rect.maxY - rect.height * 0.28),
                control2: CGPoint(x: cx - r, y: headY + r * 0.55)
            )
            path.addArc(
                center: CGPoint(x: cx, y: headY),
                radius: r,
                startAngle: .degrees(180),
                endAngle: .degrees(0),
                clockwise: false
            )
            path.addCurve(
                to: CGPoint(x: cx, y: rect.maxY),
                control1: CGPoint(x: cx + r, y: headY + r * 0.55),
                control2: CGPoint(x: cx + r * 0.5, y: rect.maxY - rect.height * 0.28)
            )
            path.closeSubpath()
            return path
        }
    }

    private struct GpsMapCameraMiniIcon: View {
        var body: some View {
            ZStack {
                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                    .fill(Color(red: 56.0 / 255.0, green: 189.0 / 255.0, blue: 248.0 / 255.0))
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    HStack(spacing: 0) {
                        Color(red: 74.0 / 255.0, green: 222.0 / 255.0, blue: 128.0 / 255.0)
                        Color(red: 250.0 / 255.0, green: 204.0 / 255.0, blue: 21.0 / 255.0)
                    }
                    .frame(height: 6)
                }
                Circle()
                    .fill(Color(red: 15.0 / 255.0, green: 23.0 / 255.0, blue: 42.0 / 255.0))
                    .frame(width: 9, height: 9)
                    .overlay(Circle().stroke(Color(red: 56.0 / 255.0, green: 189.0 / 255.0, blue: 248.0 / 255.0), lineWidth: 1))
                Circle()
                    .fill(Color.white.opacity(0.9))
                    .frame(width: 2.5, height: 2.5)
                    .offset(x: -1, y: -1)
            }
            .clipShape(RoundedRectangle(cornerRadius: 3.5, style: .continuous))
        }
    }

    private var zoomSliderRow: some View {
        HStack(spacing: 10) {
            Button {
                Haptics.light()
                camera.setZoom(camera.zoomFactor - 0.5)
                pinchBaseZoom = camera.zoomFactor
            } label: {
                Image(systemName: "minus.magnifyingglass")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(palette.textMuted)
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)

            Slider(
                value: Binding(
                    get: { Double(camera.zoomFactor) },
                    set: {
                        camera.setZoom(CGFloat($0))
                        pinchBaseZoom = camera.zoomFactor
                    }
                ),
                in: (camera.hasUltraWide && camera.position == .back ? 0.5 : 1.0)...4.0,
                step: 0.1
            )
            .tint(palette.accent10)

            Button {
                Haptics.light()
                camera.setZoom(camera.zoomFactor + 0.5)
                pinchBaseZoom = camera.zoomFactor
            } label: {
                Image(systemName: "plus.magnifyingglass")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(palette.textMuted)
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)

            Text(String(format: "%.1fx", camera.zoomFactor))
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(palette.textPrimary)
                .frame(width: 40, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(palette.surface30)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                )
        )
    }

    private var shutterDock: some View {
        HStack {
            Button {
                Haptics.light()
                withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                    appState.activeTab = .gallery
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.accent10)
                    Text("Galeri")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(palette.textPrimary)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(Capsule().fill(palette.fill))
            }
            .buttonStyle(.plain)

            Spacer()

            // Authentic iOS Double-Ring Shutter
            Button {
                guard !isCapturing else { return }
                Task { await captureNow() }
            } label: {
                ZStack {
                    Circle()
                        .strokeBorder(palette.accent10, lineWidth: 3.5)
                        .frame(width: 74, height: 74)

                    Circle()
                        .fill(palette.accent10)
                        .frame(width: 60, height: 60)
                        .scaleEffect(isCapturing ? 0.88 : 1.0)
                        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isCapturing)

                    if isCapturing {
                        ProgressView()
                            .tint(palette.accentForeground)
                    } else {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(palette.accentForeground)
                    }
                }
            }
            .buttonStyle(.plain)
            .disabled(isCapturing || camera.errorMessage != nil)
            .accessibilityLabel("Ambil foto sholat")

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                TimelineView(.periodic(from: .now, by: 1.0)) { ctx in
                    let t = CameraClock.effectiveTime(now: ctx.date, state: clockState)
                    Text(CameraClock.formatClockWithSeconds(t))
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(palette.textPrimary)
                }
                Text(clockState.syncToPhone ? "Sinkron HP" : "Custom Live")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(clockState.syncToPhone ? palette.success : palette.accent10)
            }
            .frame(width: 96, alignment: .trailing)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(palette.surface30)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                )
        )
    }

    private var realTimeClockAndWatermarkPanel: some View {
        @Bindable var bindableState = appState
        let currentEffective = CameraClock.effectiveTime(now: Date(), state: clockState)

        return VStack(spacing: 0) {
            // Row 1: Sync to Phone Toggle (Default ON)
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: clockState.syncToPhone ? "iphone.radiowaves.left.and.right" : "clock.badge.checkmark.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(clockState.syncToPhone ? palette.success : palette.accent10)
                    .frame(width: 36, height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(clockState.syncToPhone ? palette.successSoft : palette.accentSoft)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("Sinkron Waktu HP")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.textPrimary)

                        TimelineView(.periodic(from: .now, by: 1.0)) { ctx in
                            let t = CameraClock.effectiveTime(now: ctx.date, state: clockState)
                            Text(CameraClock.formatClockWithSeconds(t))
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(palette.textPrimary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(RoundedRectangle(cornerRadius: 6).fill(palette.fill))
                        }
                    }

                    Text(
                        clockState.syncToPhone
                            ? "Otomatis ikut jam iPhone. Matikan untuk atur waktu real-time."
                            : "Mode manual aktif · jam terus berjalan & ikut ke watermark."
                    )
                    .font(.system(size: 11))
                    .foregroundStyle(palette.textMuted)
                }

                Spacer(minLength: 4)

                Toggle("", isOn: Binding(
                    get: { clockState.syncToPhone },
                    set: { newValue in
                        Haptics.selection()
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                            clockState = CameraClock.setSyncToPhone(newValue)
                            activeTemplateID = nil
                        }
                    }
                ))
                .labelsHidden()
                .tint(palette.success)
            }
            .padding(14)

            // Row 2: Expanded Real-Time Custom Date & Clock Controls (When Sync OFF)
            if !clockState.syncToPhone {
                Rectangle().fill(palette.separator).frame(height: 1)

                VStack(spacing: 12) {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Tanggal Watermark")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(palette.textSecondary)

                            DatePicker(
                                "",
                                selection: Binding(
                                    get: { currentEffective },
                                    set: { picked in
                                        activeTemplateID = nil
                                        clockState = CameraClock.applyPickedDate(
                                            now: Date(),
                                            state: clockState,
                                            pickedDate: picked
                                        )
                                    }
                                ),
                                displayedComponents: .date
                            )
                            .labelsHidden()
                            .tint(palette.accent10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 8)
                            .frame(minHeight: 44)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(palette.base60)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(palette.borderSubtle, lineWidth: 1)
                                    )
                            )
                        }

                        VStack(alignment: .leading, spacing: 5) {
                            Text("Jam Real-time (24 Jam)")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(palette.textSecondary)

                            DatePicker(
                                "",
                                selection: Binding(
                                    get: { currentEffective },
                                    set: { picked in
                                        activeTemplateID = nil
                                        clockState = CameraClock.applyPickedTime(
                                            now: Date(),
                                            state: clockState,
                                            pickedTime: picked
                                        )
                                    }
                                ),
                                displayedComponents: .hourAndMinute
                            )
                            .labelsHidden()
                            .tint(palette.accent10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 8)
                            .frame(minHeight: 44)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(palette.base60)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(palette.borderSubtle, lineWidth: 1)
                                    )
                            )
                        }
                    }

                    // Quick Nudge Buttons + Reset to Phone
                    HStack(spacing: 6) {
                        ForEach(nudgeOptions, id: \.self) { delta in
                            Button {
                                Haptics.selection()
                                activeTemplateID = nil
                                clockState = CameraClock.nudge(state: clockState, deltaMinutes: delta)
                            } label: {
                                Text(delta > 0 ? "+\(delta)m" : "\(delta)m")
                                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(palette.textPrimary)
                                    .frame(minWidth: 44, minHeight: 44)
                                    .background(
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .fill(palette.base60)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                                    .strokeBorder(palette.borderSubtle, lineWidth: 1)
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                        }

                        Spacer()

                        Button {
                            Haptics.light()
                            resetToPhoneClock()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.counterclockwise")
                                    .font(.system(size: 11, weight: .bold))
                                Text("Ikut HP")
                                    .font(.system(size: 11.5, weight: .bold))
                            }
                            .foregroundStyle(palette.textSecondary)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(palette.fill))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(14)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            // Row 3: Live Watermark Preview Strip + Editable Note
            Rectangle().fill(palette.separator).frame(height: 1)

            VStack(alignment: .leading, spacing: 10) {
                TimelineView(.periodic(from: .now, by: 1.0)) { ctx in
                    let t = CameraClock.effectiveTime(now: ctx.date, state: clockState)
                    let det = PrayerDetector.detectPrayerType(for: t)
                    HStack {
                        Text(PrayerDetector.formatWatermarkTimestamp(t))
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)

                        Spacer()

                        Text("Tab: \(det.prayer.docsTabName)")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.accent10)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(palette.accentSoft))
                    }
                }

                HStack(spacing: 8) {
                    Image(systemName: "tag.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.textMuted)

                    TextField("Captured by GPS Map Camera", text: $bindableState.profile.customNote)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(palette.textPrimary)
                        .textInputAutocapitalization(.sentences)
                        .submitLabel(.done)
                }
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(palette.base60)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(palette.borderSubtle, lineWidth: 1)
                        )
                )
            }
            .padding(14)
        }
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(palette.surface30)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                )
        )
    }

    private func captureNow() async {
        isCapturing = true
        Haptics.heavy()
        withAnimation(.easeOut(duration: 0.08)) { flashVisible = true }
        Task {
            try? await Task.sleep(nanoseconds: 140_000_000)
            withAnimation(.easeOut(duration: 0.16)) { flashVisible = false }
        }

        defer { isCapturing = false }

        let capturedAt = CameraClock.effectiveTime(now: Date(), state: clockState)
        guard let rawImage = await camera.capturePhoto() else {
            Haptics.error()
            appState.showToast(.error, "Gagal mengambil foto dari kamera.")
            return
        }

        let jpegData = await WatermarkRenderer.render(
            sourceImage: rawImage,
            location: appState.locationService.locationInfo,
            capturedAt: capturedAt,
            note: appState.profile.customNote,
            aspectRatio: aspectRatio,
            applyWatermark: true
        )

        let captured = CapturedPhoto(
            id: UUID(),
            jpegData: jpegData,
            fileName: "sholat_\(Int(capturedAt.timeIntervalSince1970 * 1000)).jpg",
            capturedAt: capturedAt,
            source: .camera,
            location: appState.locationService.locationInfo,
            hasWatermark: true
        )

        appState.handleCameraCaptured(captured)
    }
}
