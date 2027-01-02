import PhotosUI
import SwiftUI
import UIKit
import UserNotifications

struct GalleryView: View {
    @Environment(AppState.self) private var appState

    @State private var selectedPickerItems: [PhotosPickerItem] = []
    @State private var useAI = true
    @State private var applyWatermark = false
    @State private var onlyPendingUnique = true
    @State private var lightboxPhoto: (data: Data, caption: String)?

    private var palette: ThemePalette { appState.palette }

    private var annotatedItems: [BatchPhotoItem] {
        PrayerDetector.annotateAndSortBatch(appState.batchItems, against: appState.history)
    }

    private var skippedCount: Int {
        annotatedItems.filter { $0.isDuplicate || $0.alreadySubmitted }.count
    }

    private var eligibleItems: [BatchPhotoItem] {
        if onlyPendingUnique {
            return annotatedItems.filter { !$0.isDuplicate && !$0.alreadySubmitted }
        }
        return annotatedItems.filter { !$0.sent }
    }

    private var visibleItems: [BatchPhotoItem] {
        onlyPendingUnique ? eligibleItems : annotatedItems
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                studioHeroDropzone
                    .staggeredEntrance(index: 0)

                pipelineToggleStrip
                    .staggeredEntrance(index: 1)

                if let errorMessage = appState.batchErrorMessage {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(palette.danger)
                        Text(errorMessage)
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(palette.danger)
                        Spacer(minLength: 0)
                    }
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(palette.dangerSoft)
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(palette.danger.opacity(0.35), lineWidth: 0.9)
                            )
                    )
                    .transition(.scale(scale: 0.95).combined(with: .opacity))
                }

                if !annotatedItems.isEmpty {
                    batchDispatchDock
                        .staggeredEntrance(index: 2)

                    queueList
                        .staggeredEntrance(index: 3)
                } else {
                    emptyWorkflowHints
                        .staggeredEntrance(index: 2)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 114)
        }
        .onChange(of: selectedPickerItems) { _, newItems in
            guard !newItems.isEmpty else { return }
            let picked = newItems
            selectedPickerItems = []
            Task { await processImportedItems(picked) }
        }
        .fullScreenCover(
            isPresented: Binding(
                get: { lightboxPhoto != nil },
                set: { if !$0 { lightboxPhoto = nil } }
            )
        ) {
            if let item = lightboxPhoto {
                PhotoLightboxView(imageData: item.data, caption: item.caption)
            }
        }
    }

    // MARK: - 1. Studio Batch Dropzone Hero

    private var studioHeroDropzone: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("BATCH STUDIO")
                            .font(.system(size: 9.5, weight: .black, design: .monospaced))
                            .tracking(1.1)
                            .foregroundStyle(palette.accentForeground)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(palette.accent10))

                        if !annotatedItems.isEmpty {
                            Text("\(annotatedItems.count) foto")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(palette.textSecondary)
                        }
                    }

                    Text("Impor Galeri")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textPrimary)

                    Text("Baca watermark & EXIF otomatis, urut lama → baru, lalu kirim massal ke Google Docs.")
                        .font(.system(size: 12.5, weight: .medium, design: .rounded))
                        .foregroundStyle(palette.textMuted)
                }

                Spacer(minLength: 4)

                ZStack {
                    Circle()
                        .fill(palette.accentSoft)
                        .frame(width: 48, height: 48)
                        .overlay(Circle().strokeBorder(palette.accent10.opacity(0.38), lineWidth: 1))
                    Image(systemName: "photo.stack.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(palette.accent10)
                }
            }

            if let progress = appState.batchImportProgress {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        HStack(spacing: 6) {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(palette.accent10)
                            Text("Menganalisis foto...")
                                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.textPrimary)
                        }
                        Spacer()
                        Text("\(progress.done)/\(progress.total)")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(palette.accent10)
                    }
                    SolarProgressRail(
                        progress: Double(progress.done) / Double(max(1, progress.total)),
                        palette: palette,
                        height: 6
                    )
                }
                .padding(13)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(palette.base60.opacity(0.72))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(palette.accent10.opacity(0.35), lineWidth: 0.9))
                )
            } else {
                PhotosPicker(
                    selection: $selectedPickerItems,
                    maxSelectionCount: 20,
                    matching: .images,
                    photoLibrary: .shared()
                ) {
                    HStack(spacing: 10) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 18, weight: .bold))
                        Text(annotatedItems.isEmpty ? "Pilih Foto dari Galeri iPhone" : "Pilih Ulang / Tambah Foto")
                            .font(.system(size: 14.5, weight: .bold, design: .rounded))
                        Spacer(minLength: 4)
                        Text("Maks 20")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(palette.accentForeground.opacity(0.14)))
                    }
                    .foregroundStyle(palette.accentForeground)
                    .padding(.horizontal, 16)
                    .frame(height: 52)
                    .background(Capsule().fill(palette.accent10))
                    .shadow(color: palette.accent10.opacity(0.30), radius: 12, y: 5)
                }
                .buttonStyle(TactileSpringButtonStyle())
                .disabled(appState.batchSendingStatus != nil)
            }
        }
        .padding(18)
        .noirGlassCard(palette: palette, cornerRadius: 28, tintAccent: true)
    }

    // MARK: - 2. Pipeline Tactile Toggle Pills

    private var pipelineToggleStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                togglePill(
                    icon: "sparkles",
                    title: "AI Deteksi",
                    isActive: useAI
                ) {
                    Haptics.selection()
                    withAnimation(LivingMotion.liquid) {
                        useAI.toggle()
                    }
                }

                togglePill(
                    icon: "mappin.and.ellipse",
                    title: "Watermark GPS",
                    isActive: applyWatermark
                ) {
                    Haptics.selection()
                    withAnimation(LivingMotion.liquid) {
                        applyWatermark.toggle()
                    }
                }

                if skippedCount > 0 {
                    togglePill(
                        icon: "line.3.horizontal.decrease.circle.fill",
                        title: onlyPendingUnique ? "Baru Saja (\(eligibleItems.count))" : "Semua (\(annotatedItems.count))",
                        isActive: onlyPendingUnique
                    ) {
                        Haptics.selection()
                        withAnimation(LivingMotion.liquid) {
                            onlyPendingUnique.toggle()
                        }
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func togglePill(icon: String, title: String, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .bold))
                Text(title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
            .foregroundStyle(isActive ? palette.accentForeground : palette.textSecondary)
            .padding(.horizontal, 14)
            .frame(height: 38)
            .noirGlassPill(palette: palette, isActive: isActive)
        }
        .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.93))
    }

    // MARK: - 3. Batch Dispatch Dock

    private var batchDispatchDock: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("\(eligibleItems.count) Siap Kirim")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(palette.textPrimary)

                        if skippedCount > 0 {
                            Text("\(skippedCount) di Docs")
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(palette.success)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2.5)
                                .background(Capsule().fill(palette.successSoft))
                        }
                    }

                    Text("Urutan otomatis: lama → baru")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(palette.textMuted)
                }

                Spacer()

                Button {
                    Haptics.light()
                    withAnimation(LivingMotion.liquid) {
                        appState.batchItems.removeAll()
                        appState.batchErrorMessage = nil
                    }
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(palette.danger)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(palette.dangerSoft))
                }
                .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.88))
                .disabled(appState.batchSendingStatus != nil)
                .accessibilityLabel("Bersihkan antrean galeri")
            }

            if let sending = appState.batchSendingStatus {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        ProgressView()
                            .controlSize(.mini)
                            .tint(palette.accent10)
                        Text("Mengirim \(sending.label)")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                        Spacer()
                        Text("\(sending.current)/\(sending.total)")
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(palette.accent10)
                    }
                    SolarProgressRail(
                        progress: Double(sending.current) / Double(max(1, sending.total)),
                        palette: palette,
                        height: 6
                    )
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(palette.base60.opacity(0.75))
                )
            } else {
                Button {
                    Task { await sendAllEligible() }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "paperplane.fill")
                            .font(.system(size: 13.5, weight: .bold))
                        Text("Kirim \(eligibleItems.count) Foto ke Google Docs")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .monospacedDigit()
                    }
                    .foregroundStyle(eligibleItems.isEmpty ? palette.textMuted : palette.accentForeground)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(
                        Capsule()
                            .fill(eligibleItems.isEmpty ? palette.fill : palette.accent10)
                    )
                    .shadow(color: eligibleItems.isEmpty ? .clear : palette.accent10.opacity(0.28), radius: 10, y: 4)
                }
                .buttonStyle(TactileSpringButtonStyle())
                .disabled(eligibleItems.isEmpty)
            }
        }
        .padding(16)
        .noirGlassCard(palette: palette, cornerRadius: 24)
    }

    // MARK: - 4. Queue Cards

    private var queueList: some View {
        LazyVStack(spacing: 12) {
            ForEach(visibleItems) { item in
                batchRowCard(item)
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
            }
        }
        .animation(LivingMotion.liquid, value: visibleItems.map(\.id))
    }

    private func batchRowCard(_ item: BatchPhotoItem) -> some View {
        let isSkipped = item.isDuplicate || item.alreadySubmitted

        return HStack(alignment: .top, spacing: 12) {
            // Thumbnail Preview (tappable lightbox)
            Button {
                Haptics.light()
                lightboxPhoto = (item.photo.jpegData, "\(item.jenisIbadah.docsTabName) · \(item.tanggal) \(item.waktu)")
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    if let uiImage = ImageDecodeCache.image(for: item.photo.id, data: item.photo.jpegData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 72, height: 94)
                            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .strokeBorder(palette.borderStrong, lineWidth: 0.9)
                            )
                    } else {
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(palette.elevated)
                            .frame(width: 72, height: 94)
                    }

                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(4.5)
                        .background(Circle().fill(Color.black.opacity(0.65)))
                        .padding(5)
                }
            }
            .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.94))

            VStack(alignment: .leading, spacing: 8) {
                // Row 1: Prayer Tab Menu + Detail + Delete
                HStack(spacing: 6) {
                    Menu {
                        ForEach(PrayerType.docsTabCases) { tab in
                            Button(tab.displayLabel) {
                                Haptics.selection()
                                updateItem(item.id) { $0.jenisIbadah = tab }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(item.jenisIbadah.shortLabel)
                                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.accent10)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(palette.accent10.opacity(0.8))
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 30)
                        .background(
                            Capsule()
                                .fill(palette.accentSoft)
                                .overlay(Capsule().strokeBorder(palette.accent10.opacity(0.38), lineWidth: 0.9))
                        )
                    }

                    Spacer(minLength: 4)

                    Button {
                        Haptics.light()
                        appState.selectBatchItemForSubmit(item)
                    } label: {
                        Text("Edit")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.textPrimary)
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .background(
                                Capsule()
                                    .fill(palette.elevated)
                                    .overlay(Capsule().strokeBorder(palette.borderSubtle, lineWidth: 0.85))
                            )
                    }
                    .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.90))

                    Button {
                        Haptics.light()
                        withAnimation(LivingMotion.liquid) {
                            appState.batchItems.removeAll { $0.id == item.id }
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(palette.textMuted)
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(palette.elevated))
                    }
                    .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.88))
                    .accessibilityLabel("Hapus foto ini")
                }

                // Row 2: Compact Date & Time Pickers
                HStack(spacing: 6) {
                    DatePicker(
                        "",
                        selection: Binding(
                            get: { PrayerDetector.parseYMD(item.tanggal) },
                            set: { newDate in
                                updateItem(item.id) {
                                    $0.tanggal = PrayerDetector.formatDateInput(newDate)
                                    $0.timeReadFailed = false
                                }
                            }
                        ),
                        displayedComponents: .date
                    )
                    .labelsHidden()
                    .tint(palette.accent10)
                    .scaleEffect(0.86, anchor: .leading)
                    .frame(height: 30)

                    DatePicker(
                        "",
                        selection: Binding(
                            get: { timeStringToDate(item.waktu, baseDate: item.tanggal) },
                            set: { newTime in
                                updateItem(item.id) {
                                    $0.waktu = PrayerDetector.formatTimeInput(newTime)
                                    $0.timeReadFailed = false
                                }
                            }
                        ),
                        displayedComponents: .hourAndMinute
                    )
                    .labelsHidden()
                    .tint(palette.accent10)
                    .scaleEffect(0.86, anchor: .leading)
                    .frame(height: 30)
                }

                // Row 3: AI Catatan Selector
                HStack(spacing: 6) {
                    if item.aiCatatanDetected {
                        HStack(spacing: 3) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 9, weight: .bold))
                            Text("AI")
                                .font(.system(size: 9.5, weight: .bold))
                        }
                        .foregroundStyle(palette.accent10)
                        .padding(.horizontal, 7)
                        .frame(height: 28)
                        .background(Capsule().fill(palette.accentSoft))
                    }

                    Menu {
                        ForEach(appState.customCatatanPresets + AppConstants.catatanPresets, id: \.self) { preset in
                            Button(preset) {
                                Haptics.selection()
                                appState.updateBatchItemCatatan(id: item.id, catatan: preset)
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(item.catatan)
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(palette.textPrimary)
                                .lineLimit(1)
                            Spacer(minLength: 2)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(palette.textMuted)
                        }
                        .padding(.horizontal, 9)
                        .frame(maxWidth: .infinity)
                        .frame(height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(palette.base60.opacity(0.72))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .strokeBorder(palette.borderSubtle, lineWidth: 0.85)
                                )
                        )
                    }
                }

                // Row 4: Status Chips
                HStack(spacing: 6) {
                    if let quality = item.aiPhotoQuality, quality != "good" {
                        Text(quality == "dark" ? "Gelap" : quality == "blurry" ? "Buram" : "Cek Foto")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(palette.warning)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(palette.warning.opacity(0.16)))
                    }
                    if item.alreadySubmitted {
                        Label("Di Docs", systemImage: "checkmark.circle.fill")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(palette.success)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(palette.successSoft))
                    }
                    if item.timeReadFailed {
                        Text("Cek Waktu")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(palette.danger)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(palette.dangerSoft))
                    }
                    if item.isDuplicate && !item.alreadySubmitted {
                        Text("Duplikat")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(palette.warning)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(palette.warning.opacity(0.16)))
                    }
                    Text(item.aiReason ?? item.detectionReason)
                        .font(.system(size: 10, design: .rounded))
                        .foregroundStyle(palette.textMuted)
                        .lineLimit(1)
                }
            }
        }
        .padding(13)
        .opacity(isSkipped ? 0.72 : 1.0)
        .noirGlassCard(palette: palette, cornerRadius: 22, tintAccent: !isSkipped && !item.timeReadFailed)
    }

    // MARK: - 5. Empty State Feature Bento

    private var emptyWorkflowHints: some View {
        HStack(spacing: 10) {
            hintTile(icon: "sparkles", title: "Auto-OCR", desc: "Baca jam & jenis sholat dari watermark")
            hintTile(icon: "arrow.up.arrow.down", title: "Urut Rapi", desc: "Disusun kronologis lama ke baru")
        }
    }

    private func hintTile(icon: String, title: String, desc: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(palette.accent10)
                .frame(width: 34, height: 34)
                .background(Circle().fill(palette.accentSoft))
            Text(title)
                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                .foregroundStyle(palette.textPrimary)
            Text(desc)
                .font(.system(size: 11.5, design: .rounded))
                .foregroundStyle(palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .noirGlassCard(palette: palette, cornerRadius: 20)
    }

    // MARK: - Logic Helpers

    private func updateItem(_ id: UUID, mutate: (inout BatchPhotoItem) -> Void) {
        appState.batchItems = appState.batchItems.map { item in
            guard item.id == id else { return item }
            var copy = item
            mutate(&copy)
            return copy
        }
    }

    private func timeStringToDate(_ hhmm: String, baseDate: String) -> Date {
        let dt = PrayerDetector.parseYMD(baseDate)
        let parts = hhmm.split(separator: ":")
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: dt)
        comps.hour = parts.count == 2 ? Int(parts[0]) : 12
        comps.minute = parts.count == 2 ? Int(parts[1]) : 0
        return Calendar.current.date(from: comps) ?? dt
    }

    private func isValidYMD(_ raw: String?) -> Bool {
        guard let raw, raw.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil else {
            return false
        }
        return true
    }

    private func isValidHHMM(_ raw: String?) -> Bool {
        guard let raw, raw.range(of: #"^([01]\d|2[0-3]):[0-5]\d$"#, options: .regularExpression) != nil else {
            return false
        }
        return true
    }

    private func processImportedItems(_ items: [PhotosPickerItem]) async {
        guard appState.batchImportProgress == nil else { return }
        appState.batchErrorMessage = nil
        appState.batchImportProgress = (0, items.count)
        var built: [BatchPhotoItem] = []
        var failedCount = 0

        for (index, pickerItem) in items.enumerated() {
            do {
                guard let rawData = try await pickerItem.loadTransferable(type: Data.self),
                      let uiImage = UIImage(data: rawData) else {
                    failedCount += 1
                    appState.batchImportProgress = (index + 1, items.count)
                    continue
                }

                let exif = ExifReader.extract(from: rawData)
                var loc: LocationInfo?
                if let lat = exif.latitude, let lng = exif.longitude {
                    loc = await appState.locationService.reverseGeocode(latitude: lat, longitude: lng)
                }

                let compressed = await WatermarkRenderer.render(
                    sourceImage: uiImage,
                    location: loc,
                    capturedAt: exif.capturedAt,
                    note: appState.profile.customNote,
                    aspectRatio: .portrait34,
                    applyWatermark: applyWatermark
                )

                let photo = CapturedPhoto(
                    id: UUID(),
                    jpegData: compressed,
                    fileName: "sholat_\(Int(exif.capturedAt.timeIntervalSince1970 * 1000))_\(index).jpg",
                    capturedAt: exif.capturedAt,
                    source: .gallery,
                    location: loc,
                    hasWatermark: applyWatermark
                )

                let ai = useAI ? await SholatAPIClient.shared.analyzePhoto(jpegData: compressed) : nil
                let fallbackDetected = PrayerDetector.detectPrayerType(for: exif.capturedAt)

                let validAIDate = isValidYMD(ai?.detectedDate) ? ai?.detectedDate : nil
                let validAITime = isValidHHMM(ai?.detectedTime) ? ai?.detectedTime : nil

                let finalTanggal = validAIDate ?? PrayerDetector.formatDateInput(exif.capturedAt)
                let finalWaktu = validAITime ?? PrayerDetector.formatTimeInput(exif.capturedAt)
                let finalPrayer = PrayerType.fromAPIString(ai?.jenisIbadah)?.canonicalDocsKey
                    ?? fallbackDetected.prayer.canonicalDocsKey

                let timeReadFailed = useAI && (validAIDate == nil || validAITime == nil) && !exif.hasExifDate
                let resolvedCatatan = AppConstants.resolveInitialCatatan(
                    suggested: ai?.suggestedCatatan,
                    prayer: finalPrayer
                )

                built.append(
                    BatchPhotoItem(
                        id: UUID(),
                        photo: photo,
                        tanggal: finalTanggal,
                        waktu: finalWaktu,
                        jenisIbadah: finalPrayer,
                        catatan: resolvedCatatan.catatan,
                        aiCatatanDetected: resolvedCatatan.fromAI,
                        aiCatatanConfidence: ai?.catatanConfidence,
                        aiPhotoQuality: ai?.photoQuality,
                        aiQualityNote: ai?.qualityNote,
                        hasExifDate: exif.hasExifDate,
                        aiReason: ai?.reason,
                        detectionReason: fallbackDetected.reason,
                        timeReadFailed: timeReadFailed,
                        isDuplicate: false,
                        alreadySubmitted: false,
                        sent: false
                    )
                )
            } catch {
                failedCount += 1
            }

            appState.batchImportProgress = (index + 1, items.count)
        }

        if failedCount > 0 {
            appState.batchErrorMessage = "\(failedCount) file gagal dibaca."
        }

        await appState.refreshDocsHistory(notify: false)
        let merged = PrayerDetector.annotateAndSortBatch(built, against: appState.history)
            .filter { $0.timeReadFailed || !$0.isDuplicate }

        appState.batchItems = merged
        appState.batchImportProgress = nil

        if items.count == 1, let only = merged.first {
            appState.selectBatchItemForSubmit(only)
        } else if !merged.isEmpty {
            Haptics.success()
            appState.showToast(.info, "\(merged.count) foto siap ditinjau & dikirim ke Docs")
        }
    }

    private func sendAllEligible() async {
        let targets = eligibleItems
        guard appState.batchSendingStatus == nil, !targets.isEmpty else { return }
        appState.batchErrorMessage = nil
        var sentCount = 0

        var bgTaskId: UIBackgroundTaskIdentifier = .invalid
        bgTaskId = await MainActor.run {
            UIApplication.shared.beginBackgroundTask(withName: "SholatCamBatchUpload") {
                if bgTaskId != .invalid {
                    UIApplication.shared.endBackgroundTask(bgTaskId)
                    bgTaskId = .invalid
                }
            }
        }
        defer {
            if bgTaskId != .invalid {
                let idToEnd = bgTaskId
                Task { @MainActor in
                    UIApplication.shared.endBackgroundTask(idToEnd)
                }
            }
        }

        for (idx, item) in targets.enumerated() {
            appState.batchSendingStatus = (idx + 1, targets.count, "\(item.jenisIbadah.docsTabName) · \(item.tanggal)")
            do {
                let cleanCatatan = item.catatan.trimmingCharacters(in: .whitespacesAndNewlines)
                _ = try await SholatAPIClient.shared.submitToDocs(
                    rawDocID: appState.googleDocsID,
                    tanggal: item.tanggal,
                    waktu: item.waktu,
                    jenisIbadah: item.jenisIbadah,
                    catatan: cleanCatatan.isEmpty ? "Berjamaah di Masjid" : cleanCatatan,
                    jpegData: item.photo.jpegData,
                    fileName: item.photo.fileName
                )
                sentCount += 1
                appState.recordSubmittedPrayer(tanggal: item.tanggal, prayer: item.jenisIbadah, waktu: item.waktu)
                appState.markBatchItemSent(item.id)
            } catch {
                appState.batchErrorMessage = "Berhenti pada \(item.jenisIbadah.docsTabName) (\(item.tanggal)): \(error.localizedDescription)"
                Haptics.error()
                appState.showToast(.error, "Gagal kirim \(item.jenisIbadah.docsTabName)")
                break
            }
        }

        appState.batchSendingStatus = nil
        if sentCount > 0 {
            await appState.refreshDocsHistory(notify: false)
            Haptics.success()
            appState.showToast(.success, "\(sentCount) foto berhasil dikirim urut (lama → baru) ke Docs!")
            let content = UNMutableNotificationContent()
            content.title = "SholatCam"
            content.body = "\(sentCount) foto sholat berhasil dikirim ke Google Docs!"
            content.sound = .default
            let req = UNNotificationRequest(identifier: "sholatcam-upload-\(Date().timeIntervalSince1970)", content: content, trigger: nil)
            try? await UNUserNotificationCenter.current().add(req)
        }
    }
}
