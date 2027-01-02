import SwiftUI
import UIKit

struct CameraView: View {
    @Environment(AppState.self) private var appState

    private enum ActiveCameraSheet: Identifiable {
        case addressNote
        case clockControl
        case templates

        var id: Int {
            switch self {
            case .addressNote: return 1
            case .clockControl: return 2
            case .templates: return 3
            }
        }
    }

    @State private var camera = CameraController()
    @State private var clockState: CameraClockState = .default
    @State private var activeTemplateID: String?
    @State private var isCapturing = false
    @State private var flashVisible = false
    @State private var pinchBaseZoom: CGFloat = 1.0
    @State private var viewfinderWidth: CGFloat = 360
    @State private var showGridLines = false
    @State private var activeSheet: ActiveCameraSheet?
    @State private var showPreviewLightbox = false

    private var palette: ThemePalette { appState.palette }
    private var aspectRatio: AspectRatioOption { appState.cameraAspectRatio }
    private let nudgeOptions: [Int] = [-5, -1, 1, 5]
    private let camAccent = Color(hex: 0xFACC15)

    private var zoomOptions: [CGFloat] {
        (camera.hasUltraWide && camera.position == .back) ? [0.5, 1.0, 2.0] : [1.0, 2.0, 3.0]
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                topUtilityToolbar
                Spacer(minLength: 4)
                viewfinderStage
                Spacer(minLength: 4)
                modeSelectorStrip
                shutterControlRow
                // Reserve exact clearance for native iOS Liquid Glass Tab Bar (replaces ad area)
                Color.clear.frame(height: 68)
            }
        }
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
                    activeSheet = .templates
                }
                return
            }
            #endif
            appState.locationService.requestLocation()
        }
        .onDisappear {
            camera.stop()
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .addressNote:
                addressAndNoteSheet
            case .clockControl:
                clockControlSheet
            case .templates:
                templatesAndRatioSheet
            }
        }
        .fullScreenCover(isPresented: $showPreviewLightbox) {
            if let photo = appState.activePhoto {
                PhotoLightboxView(
                    imageData: photo.jpegData,
                    caption: "\(appState.submitPrayer.docsTabName) · \(appState.submitTanggal) \(appState.submitWaktu)"
                )
            }
        }
    }

    // MARK: - Top Pro Utility Toolbar (6 Icons matching GPS Map Camera)

    private var topUtilityToolbar: some View {
        HStack {
            // 1. Composition Grid Toggle
            Button {
                Haptics.selection()
                withAnimation(.easeInOut(duration: 0.18)) {
                    showGridLines.toggle()
                }
            } label: {
                Image(systemName: showGridLines ? "grid" : "circle.slash")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(showGridLines ? camAccent : .white.opacity(0.92))
                    .frame(width: 42, height: 42)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Toggle garis bantu kamera")

            Spacer()

            // 2. Flash Mode
            Button {
                Haptics.selection()
                camera.cycleFlash()
            } label: {
                Image(systemName: camera.flashOption.symbolName)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(camera.flashOption == .off ? .white.opacity(0.92) : camAccent)
                    .frame(width: 42, height: 42)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ubah mode lampu kilat")

            Spacer()

            // 3. Aspect Ratio Cycle
            Button {
                Haptics.selection()
                let all = AspectRatioOption.allCases
                if let idx = all.firstIndex(of: aspectRatio) {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                        appState.cameraAspectRatio = all[(idx + 1) % all.count]
                    }
                }
            } label: {
                Text(aspectRatio.rawValue)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(.white.opacity(0.85), lineWidth: 1.5)
                    )
                    .frame(minWidth: 42, minHeight: 42)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ubah rasio foto")

            Spacer()

            // 4. Switch Front / Back Camera
            Button {
                Haptics.light()
                camera.switchCamera()
            } label: {
                Image(systemName: "arrow.triangle.2.circlepath.camera")
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(.white.opacity(0.92))
                    .frame(width: 42, height: 42)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ganti kamera depan atau belakang")

            Spacer()

            // 5. GPS / Cloud Refresh
            Button {
                Haptics.light()
                appState.locationService.requestLocation()
                if !appState.pendingUploads.isEmpty {
                    appState.flushPendingUploads()
                }
                appState.showToast(.info, gpsStatusLabel)
            } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: appState.locationService.locationInfo != nil ? "icloud.and.arrow.up" : "location.slash")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(.white.opacity(0.92))

                    Circle()
                        .fill(appState.locationService.locationInfo != nil ? Color(hex: 0x10B981) : camAccent)
                        .frame(width: 7, height: 7)
                        .offset(x: 4, y: -2)
                }
                .frame(width: 42, height: 42)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Segarkan lokasi GPS dan sinkronisasi")

            Spacer()

            // 6. Camera Settings & Clock
            Button {
                Haptics.light()
                activeSheet = .clockControl
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(!clockState.syncToPhone ? camAccent : .white.opacity(0.92))
                    .frame(width: 42, height: 42)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Pengaturan waktu dan catatan kamera")
        }
        .padding(.horizontal, 14)
        .padding(.top, 2)
        .padding(.bottom, 4)
        .background(Color.black)
    }

    // MARK: - Viewfinder Stage (Preserves 100% Exact GPSWatermarkOverlayView)

    private var viewfinderStage: some View {
        ZStack {
            if let errorMsg = camera.errorMessage {
                VStack(spacing: 12) {
                    Image(systemName: "camera.metering.unknown")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(camAccent)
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
                        .foregroundStyle(.black)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 40)
                        .background(RoundedRectangle(cornerRadius: 12).fill(camAccent))
                    }
                }
            } else if camera.isSimulatorFallback {
                ZStack {
                    LinearGradient(
                        colors: [Color(hex: 0x16191D), Color(hex: 0x0A0C0E)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    VStack(spacing: 8) {
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 42, weight: .light))
                            .foregroundStyle(.white.opacity(0.32))
                        Text("Mode Preview Simulator")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                    .offset(y: -36)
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

            if showGridLines && camera.errorMessage == nil {
                ruleOfThirdsOverlay
            }

            if let pt = camera.focusIndicatorPoint {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(camAccent, lineWidth: 1.8)
                    .frame(width: 64, height: 64)
                    .position(pt)
                    .transition(.scale.combined(with: .opacity))
            }

            // Bottom Watermark Stack + Compact Zoom Pill cleanly above it
            if camera.errorMessage == nil {
                VStack(spacing: 6) {
                    if !clockState.syncToPhone {
                        HStack {
                            TimelineView(.periodic(from: .now, by: 1.0)) { ctx in
                                let t = CameraClock.effectiveTime(now: ctx.date, state: clockState)
                                HStack(spacing: 4) {
                                    Image(systemName: "clock.fill")
                                        .font(.system(size: 9.5, weight: .bold))
                                    Text(CameraClock.formatClockWithSeconds(t))
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .monospacedDigit()
                                }
                                .foregroundStyle(.black)
                                .padding(.horizontal, 9)
                                .frame(minHeight: 24)
                                .background(Capsule().fill(camAccent))
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                    }

                    Spacer()

                    // Compact Zoom Quick Pill (matches screenshot pill without covering watermark text)
                    zoomQuickPill

                    // Untouched Exact Live GPS Map Camera Watermark Preview
                    liveWatermarkOverlay
                }
                .padding(.bottom, 8)
            }

            // Capture Flash Animation
            if flashVisible {
                Color.white.opacity(0.62)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .aspectRatio(aspectRatio.numericRatio, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { viewfinderWidth = geo.size.width }
                    .onChange(of: geo.size.width) { _, newW in
                        if newW > 0 { viewfinderWidth = newW }
                    }
            }
        )
        .background(Color(hex: 0x0A0C0E))
        .clipped()
    }

    private var ruleOfThirdsOverlay: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            Path { path in
                path.move(to: CGPoint(x: w / 3, y: 0))
                path.addLine(to: CGPoint(x: w / 3, y: h))
                path.move(to: CGPoint(x: w * 2 / 3, y: 0))
                path.addLine(to: CGPoint(x: w * 2 / 3, y: h))
                path.move(to: CGPoint(x: 0, y: h / 3))
                path.addLine(to: CGPoint(x: w, y: h / 3))
                path.move(to: CGPoint(x: 0, y: h * 2 / 3))
                path.addLine(to: CGPoint(x: w, y: h * 2 / 3))
            }
            .stroke(Color.white.opacity(0.24), lineWidth: 0.7)
        }
        .allowsHitTesting(false)
    }

    private var zoomQuickPill: some View {
        HStack(spacing: 6) {
            ForEach(zoomOptions, id: \.self) { preset in
                let selected = abs(camera.zoomFactor - preset) < 0.18
                let labelText: String = {
                    if selected {
                        return preset == floor(preset) ? "\(Int(preset))x" : String(format: "%.1fx", preset)
                    }
                    return preset == floor(preset) ? "\(Int(preset))" : String(format: "%.1f", preset)
                }()

                Button {
                    Haptics.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                        camera.setZoom(preset)
                        pinchBaseZoom = preset
                    }
                } label: {
                    Text(labelText)
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(selected ? .black : .white)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(selected ? camAccent : Color.clear))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(Capsule().fill(Color.black.opacity(0.66)))
    }

    private var liveWatermarkOverlay: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { ctx in
            let t = CameraClock.effectiveTime(now: ctx.date, state: clockState)
            GPSWatermarkOverlayView(
                location: appState.locationService.locationInfo,
                timestampText: PrayerDetector.formatWatermarkTimestamp(t),
                note: appState.profile.customNote,
                containerWidth: max(220, viewfinderWidth - 4)
            )
        }
    }

    // MARK: - Mode Strip ("GALERI | FOTO | ATUR JAM | KIRIM")

    private var modeSelectorStrip: some View {
        HStack(spacing: 18) {
            Button {
                Haptics.selection()
                withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                    appState.activeTab = .gallery
                }
            } label: {
                Text("GALERI")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white.opacity(0.88))
                    .padding(.vertical, 6)
            }
            .buttonStyle(.plain)

            Text("FOTO")
                .font(.system(size: 12, weight: .heavy))
                .foregroundStyle(.black)
                .padding(.horizontal, 14)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(camAccent)
                )

            Button {
                Haptics.selection()
                activeSheet = .clockControl
            } label: {
                Text("ATUR JAM")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(!clockState.syncToPhone ? camAccent : .white.opacity(0.88))
                    .padding(.vertical, 6)
            }
            .buttonStyle(.plain)

            Button {
                Haptics.selection()
                if appState.activePhoto != nil {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        appState.activeTab = .submit
                    }
                } else {
                    activeSheet = .templates
                }
            } label: {
                Text(appState.activePhoto != nil ? "KIRIM" : "TEMPLAT")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white.opacity(0.88))
                    .padding(.vertical, 6)
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(Color.black)
    }

    // MARK: - 5-Slot Pro Shutter Dock

    private var shutterControlRow: some View {
        HStack(alignment: .center, spacing: 0) {
            // 1. Pratinjau
            Button {
                Haptics.light()
                if appState.activePhoto != nil {
                    showPreviewLightbox = true
                } else {
                    appState.activeTab = .gallery
                }
            } label: {
                VStack(spacing: 5) {
                    ZStack {
                        if let photo = appState.activePhoto, let img = ImageDecodeCache.image(for: photo.id, data: photo.jpegData) {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 40, height: 40)
                                .clipShape(Circle())
                                .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1))
                        } else {
                            Circle()
                                .fill(Color.white.opacity(0.14))
                                .frame(width: 40, height: 40)
                                .overlay(
                                    Image(systemName: "photo.on.rectangle")
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(.white.opacity(0.9))
                                )
                        }
                    }
                    Text("Pratinjau")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)

            // 2. Edit Alamat / Note
            Button {
                Haptics.light()
                activeSheet = .addressNote
            } label: {
                VStack(spacing: 5) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.system(size: 24, weight: .regular))
                        .foregroundStyle(.white)
                        .frame(height: 40)
                    Text("Edit Alamat")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)

            // 3. Center Big Gold/Yellow Pro Shutter Button
            Button {
                guard !isCapturing else { return }
                Task { await captureNow() }
            } label: {
                ZStack {
                    Circle()
                        .strokeBorder(.white, lineWidth: 3)
                        .frame(width: 72, height: 72)

                    Circle()
                        .fill(camAccent)
                        .frame(width: 60, height: 60)
                        .scaleEffect(isCapturing ? 0.88 : 1.0)
                        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isCapturing)

                    if isCapturing {
                        ProgressView()
                            .tint(.black)
                    }
                }
            }
            .buttonStyle(.plain)
            .disabled(isCapturing || camera.errorMessage != nil)
            .accessibilityLabel("Ambil foto sholat")
            .frame(maxWidth: .infinity)

            // 4. Nama Berkas / Waktu Real-time
            Button {
                Haptics.light()
                activeSheet = .clockControl
            } label: {
                VStack(spacing: 5) {
                    Image(systemName: "doc.badge.plus")
                        .font(.system(size: 24, weight: .regular))
                        .foregroundStyle(!clockState.syncToPhone ? camAccent : .white)
                        .frame(height: 40)
                    Text("Waktu/Note")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)

            // 5. Templat
            Button {
                Haptics.light()
                activeSheet = .templates
            } label: {
                VStack(spacing: 5) {
                    Image(systemName: "square.grid.2x2")
                        .font(.system(size: 24, weight: .regular))
                        .foregroundStyle(activeTemplateID != nil ? camAccent : .white)
                        .frame(height: 40)
                    Text("Templat")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.top, 4)
        .padding(.bottom, 8)
        .background(Color.black)
    }

    // MARK: - Helper Sheets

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

    private var addressAndNoteSheet: some View {
        @Bindable var bindableState = appState
        let loc = appState.locationService.locationInfo

        return NavigationStack {
            List {
                Section("Lokasi GPS Saat Ini") {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(loc?.regionTitle ?? "Menunggu lokasi GPS...")
                            .font(.headline)
                        Text(loc?.fullAddress ?? "Aktifkan izin lokasi di Pengaturan iPhone.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if let loc {
                            Text(String(format: "Lat %.6f, Long %.6f", loc.latitude, loc.longitude))
                                .font(.caption2.monospaced())
                                .foregroundStyle(.secondary)
                        }
                    }

                    Button {
                        Haptics.light()
                        appState.locationService.requestLocation()
                    } label: {
                        Label("Perbarui Lokasi GPS Sekarang", systemImage: "location.fill")
                    }
                }

                Section("Teks Note Watermark") {
                    TextField("Captured by GPS Map Camera", text: $bindableState.profile.customNote)
                        .textInputAutocapitalization(.sentences)
                }
            }
            .navigationTitle("Alamat & Note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Selesai") { activeSheet = nil }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private var clockControlSheet: some View {
        @Bindable var bindableState = appState
        let currentEffective = CameraClock.effectiveTime(now: Date(), state: clockState)

        return NavigationStack {
            List {
                Section("Waktu Watermark Real-Time") {
                    Toggle("Sinkron Waktu iPhone", isOn: Binding(
                        get: { clockState.syncToPhone },
                        set: { newValue in
                            Haptics.selection()
                            clockState = CameraClock.setSyncToPhone(newValue)
                            activeTemplateID = nil
                        }
                    ))
                    .tint(palette.accent10)

                    if !clockState.syncToPhone {
                        DatePicker(
                            "Tanggal",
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

                        DatePicker(
                            "Jam (24 Jam)",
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

                        HStack(spacing: 8) {
                            ForEach(nudgeOptions, id: \.self) { delta in
                                Button(delta > 0 ? "+\(delta)m" : "\(delta)m") {
                                    Haptics.selection()
                                    activeTemplateID = nil
                                    clockState = CameraClock.nudge(state: clockState, deltaMinutes: delta)
                                }
                                .buttonStyle(.bordered)
                            }
                            Spacer()
                            Button("Ikut HP") {
                                resetToPhoneClock()
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                }

                Section("Teks Note Watermark") {
                    TextField("Captured by GPS Map Camera", text: $bindableState.profile.customNote)
                }
            }
            .navigationTitle("Atur Jam & Catatan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Selesai") { activeSheet = nil }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var templatesAndRatioSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Rasio Kamera")
                            .font(.headline)
                            .foregroundStyle(palette.textPrimary)

                        HStack(spacing: 10) {
                            ForEach(AspectRatioOption.allCases) { opt in
                                let selected = aspectRatio == opt
                                Button {
                                    Haptics.selection()
                                    appState.cameraAspectRatio = opt
                                } label: {
                                    Text(opt.rawValue)
                                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                                        .foregroundStyle(selected ? palette.accentForeground : palette.textPrimary)
                                        .frame(maxWidth: .infinity)
                                        .frame(minHeight: 42)
                                        .background(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .fill(selected ? palette.accent10 : palette.surface30)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    MissingPrayerTemplatesCard(
                        history: appState.history,
                        dailyTimes: appState.dailyTimes,
                        palette: palette,
                        activeTemplateID: activeTemplateID,
                        onSelectTemplate: { slot in
                            applyMissingTemplate(slot)
                            activeSheet = nil
                        },
                        onClearTemplate: resetToPhoneClock
                    )
                }
                .padding(16)
            }
            .background(palette.base60)
            .navigationTitle("Templat & Rasio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tutup") { activeSheet = nil }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    // MARK: - Capture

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
