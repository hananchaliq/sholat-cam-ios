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
        ScrollView {
            VStack(spacing: 16) {
                headerRow
                uploadPickerCard
                optionsCard

                if let errorMessage = appState.batchErrorMessage {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(palette.danger)
                        Text(errorMessage)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(palette.danger)
                        Spacer()
                    }
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(palette.dangerSoft)
                    )
                }

                if !annotatedItems.isEmpty {
                    queueToolbar
                    queueList
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 108)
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

    private var headerRow: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Galeri Batch")
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundStyle(palette.textPrimary)
            Text("OCR watermark AI Gemini, urut tanggal lama → baru, & kirim otomatis.")
                .font(.system(size: 12.5))
                .foregroundStyle(palette.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 2)
    }

    private var uploadPickerCard: some View {
        PhotosPicker(
            selection: $selectedPickerItems,
            maxSelectionCount: 100,
            matching: .images
        ) {
            VStack(spacing: 12) {
                Image(systemName: "photo.badge.plus.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(palette.accent10)
                    .frame(width: 54, height: 54)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(palette.accentSoft)
                    )

                VStack(spacing: 4) {
                    if let progress = appState.batchImportProgress {
                        Text("Menganalisis \(progress.done) / \(progress.total) foto...")
                            .font(.system(size: 15.5, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.textPrimary)
                    } else {
                        Text("Import 1 atau Banyak Foto (50–100+)")
                            .font(.system(size: 15.5, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.textPrimary)
                    }

                    Text("Ketuk untuk memilih dari Galeri iPhone. AI membaca tanggal & jam 24h dari watermark gambar.")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.textMuted)
                        .multilineTextAlignment(.center)
                }

                if let progress = appState.batchImportProgress, progress.total > 0 {
                    let ratio = Double(progress.done) / Double(progress.total)
                    VStack(spacing: 4) {
                        ProgressView(value: ratio)
                            .tint(palette.accent10)
                        Text("\(Int(round(ratio * 100)))% selesai")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(palette.accent10)
                    }
                    .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(22)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(palette.surface30)
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(
                                palette.borderStrong,
                                style: StrokeStyle(lineWidth: 1.5, dash: [7, 5])
                            )
                    )
            )
        }
        .buttonStyle(.plain)
        .disabled(appState.batchImportProgress != nil || appState.batchSendingStatus != nil)
    }

    private var optionsCard: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    Haptics.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                        useAI.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 12, weight: .bold))
                        Text("AI OCR")
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        Circle()
                            .fill(useAI ? palette.accentForeground : palette.textMuted)
                            .frame(width: 6, height: 6)
                    }
                    .foregroundStyle(useAI ? palette.accentForeground : palette.textSecondary)
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(
                        Capsule()
                            .fill(useAI ? palette.accent10 : palette.surface30)
                            .overlay(Capsule().strokeBorder(useAI ? Color.clear : palette.borderSubtle, lineWidth: 1))
                    )
                }
                .buttonStyle(.plain)

                Button {
                    Haptics.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                        applyWatermark.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "mappin.and.ellipse")
                            .font(.system(size: 12, weight: .bold))
                        Text("Watermark GPS")
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(applyWatermark ? palette.accentForeground : palette.textSecondary)
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(
                        Capsule()
                            .fill(applyWatermark ? palette.accent10 : palette.surface30)
                            .overlay(Capsule().strokeBorder(applyWatermark ? Color.clear : palette.borderSubtle, lineWidth: 1))
                    )
                }
                .buttonStyle(.plain)

                if skippedCount > 0 {
                    Button {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                            onlyPendingUnique.toggle()
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "line.3.horizontal.decrease.circle")
                                .font(.system(size: 12, weight: .bold))
                            Text(onlyPendingUnique ? "Baru Saja (\(eligibleItems.count))" : "Semua (\(annotatedItems.count))")
                                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(onlyPendingUnique ? palette.accent10 : palette.textSecondary)
                        .padding(.horizontal, 14)
                        .frame(height: 40)
                        .background(
                            Capsule()
                                .fill(onlyPendingUnique ? palette.accentSoft : palette.surface30)
                                .overlay(Capsule().strokeBorder(onlyPendingUnique ? palette.accent10.opacity(0.4) : palette.borderSubtle, lineWidth: 1))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
    }

    private var queueToolbar: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("\(eligibleItems.count) siap kirim")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundStyle(palette.textPrimary)

                if skippedCount > 0 {
                    Text("(\(skippedCount) sudah di Docs)")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(palette.textMuted)
                }

                Spacer()

                Text("Lama → Baru")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(palette.fill))
            }

            HStack(spacing: 8) {
                if skippedCount > 0 {
                    Button {
                        Haptics.selection()
                        onlyPendingUnique.toggle()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "line.3.horizontal.decrease.circle")
                            Text(onlyPendingUnique ? "Filter Docs (\(skippedCount))" : "Semua")
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(onlyPendingUnique ? palette.accent10 : palette.textSecondary)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 42)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(onlyPendingUnique ? palette.accentSoft : palette.base60)
                        )
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    Haptics.light()
                    appState.batchItems = []
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.textMuted)
                        .frame(width: 42, height: 42)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(palette.base60)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Hapus semua antrian")

                if !eligibleItems.isEmpty {
                    Button {
                        Task { await sendAllEligible() }
                    } label: {
                        HStack(spacing: 6) {
                            if let sending = appState.batchSendingStatus {
                                ProgressView()
                                    .tint(palette.accentForeground)
                                Text("\(sending.current)/\(sending.total)")
                                    .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                            } else {
                                Image(systemName: "paperplane.fill")
                                Text("Kirim Semua (\(eligibleItems.count))")
                                    .font(.system(size: 13, weight: .bold))
                            }
                        }
                        .foregroundStyle(palette.accentForeground)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 42)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(palette.accent10)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(appState.batchSendingStatus != nil)
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(palette.surface30)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                )
        )
    }

    private var queueList: some View {
        LazyVStack(spacing: 10) {
            ForEach(visibleItems) { item in
                batchRowCard(item)
            }
        }
    }

    private func batchRowCard(_ item: BatchPhotoItem) -> some View {
        let isSkipped = item.isDuplicate || item.alreadySubmitted

        return HStack(alignment: .top, spacing: 12) {
            Button {
                lightboxPhoto = (
                    item.photo.jpegData,
                    "\(item.jenisIbadah.docsTabName) · \(item.tanggal) \(item.waktu)"
                )
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    if let uiImage = UIImage(data: item.photo.jpegData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                    } else {
                        palette.elevated
                    }
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(4)
                        .background(RoundedRectangle(cornerRadius: 5).fill(.black.opacity(0.6)))
                        .padding(4)
                }
                .frame(width: 68, height: 84)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Menu {
                        ForEach(PrayerType.docsTabCases) { tab in
                            Button(tab.docsTabName) {
                                updateItem(item.id) { $0.jenisIbadah = tab }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(item.jenisIbadah.docsTabName)
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .lineLimit(1)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .foregroundStyle(palette.textPrimary)
                        .padding(.horizontal, 9)
                        .frame(minHeight: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(palette.base60)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .strokeBorder(palette.borderStrong, lineWidth: 1)
                                )
                        )
                    }

                    Spacer()

                    Button {
                        appState.selectBatchItemForSubmit(item)
                    } label: {
                        Text("Detail")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(palette.textPrimary)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 32)
                            .background(RoundedRectangle(cornerRadius: 9).fill(palette.base60))
                    }
                    .buttonStyle(.plain)

                    Button {
                        Haptics.light()
                        appState.batchItems.removeAll { $0.id == item.id }
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(palette.textMuted)
                            .frame(width: 32, height: 32)
                            .background(RoundedRectangle(cornerRadius: 9).fill(palette.base60))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Hapus foto ini")
                }

                // Inline Date & Time Editors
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
                    .scaleEffect(0.88, anchor: .leading)
                    .frame(height: 32)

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
                    .scaleEffect(0.88, anchor: .leading)
                    .frame(height: 32)
                }

                // Inline Catatan Selector (AI-detected situation per photo)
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
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(palette.accentSoft)
                        )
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
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(palette.textPrimary)
                                .lineLimit(1)
                            Spacer(minLength: 2)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(palette.textMuted)
                        }
                        .padding(.horizontal, 8)
                        .frame(maxWidth: .infinity)
                        .frame(height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(palette.base60)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                                )
                        )
                    }
                }

                // Status badges
                HStack(spacing: 6) {
                    if let quality = item.aiPhotoQuality, quality != "good" {
                        Text(quality == "dark" ? "Foto Gelap" : quality == "blurry" ? "Buram" : "Cek Foto")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(palette.warning)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(palette.warning.opacity(0.16)))
                    }
                    if item.alreadySubmitted {
                        Label("Sudah di Docs", systemImage: "checkmark.circle.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(palette.success)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(palette.successSoft))
                    }
                    if item.timeReadFailed {
                        Text("Cek Waktu Manual")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(palette.danger)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(palette.dangerSoft))
                    }
                    if item.isDuplicate && !item.alreadySubmitted {
                        Text("Duplikat")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(palette.warning)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(palette.warning.opacity(0.16)))
                    }
                    Text(item.aiReason ?? item.detectionReason)
                        .font(.system(size: 10.5))
                        .foregroundStyle(palette.textMuted)
                        .lineLimit(1)
                }
            }
        }
        .padding(12)
        .opacity(isSkipped ? 0.78 : 1.0)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(palette.surface30)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                )
        )
    }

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

        // Refresh Google Docs history as single source of truth before deduplicating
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
